-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : Orchestration
-- SCRIPT   : 01_activate_task_chain.sql
-- VERSION  : V4 — Production-ready Finalizer
-- ============================================================
-- FIXES:
-- [OBS-1] Finalizer now checks ENTIRE DAG state via GRAPH_RUN_GROUP_ID
--         Not just root task state — catches all intermediate failures
-- [OBS-1] SYSTEM$WAIT guard prevents reading stale TASK_HISTORY
--         Polls with 30s intervals, max 3 minute timeout
-- [OBS-1] NOTES field captures exact failed task names + RUN_ID
--         for direct TASK_HISTORY lookup
--
-- TRACEABILITY CHAIN:
--   PIPELINE_AUDIT_LOG → terminal state + failed task names + RUN_ID
--   TASK_HISTORY       → per-task error messages + stack traces
--   QUERY_HISTORY      → exact SQL that failed + session context
-- ============================================================
-- FULL TASK CHAIN:
--
--  TASK_RAW_CUSTOMERS  (Root — hourly CRON)
--    └─► TASK_RAW_ACCOUNTS
--          └─► TASK_RAW_TRANSACTIONS
--                └─► TASK_RAW_BRANCHES
--                      └─► TASK_RAW_CARDS
--                            ├─► TASK_STG_CUSTOMERS    ─┐
--                            ├─► TASK_STG_ACCOUNTS      │ parallel fan-out
--                            ├─► TASK_STG_TRANSACTIONS  │
--                            ├─► TASK_STG_BRANCHES      │
--                            └─► TASK_STG_CARDS        ─┘
--                                                        │ all 5 must complete
--                                              TASK_DIM_CUSTOMERS
--                                                ├─► TASK_DIM_ACCOUNTS  ─┐
--                                                ├─► TASK_DIM_BRANCHES   │ parallel
--                                                └─► TASK_DIM_CARDS     ─┘
--                                                                         │
--                                                       TASK_FACT_TRANSACTIONS
--                                                                         │
--                                                       Dynamic Tables auto-refresh
--
--  TASK_PIPELINE_FINALIZER  (independent observer — tied to root via FINALIZE)
--  Runs once after entire DAG terminates — success OR failure
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ============================================================
-- FINALIZER TASK — Production-grade DAG state capture
-- ============================================================
CREATE OR REPLACE TASK CONTROL.TASK_PIPELINE_FINALIZER
    WAREHOUSE = BANKING_WH
    FINALIZE  = CONTROL.TASK_RAW_CUSTOMERS
    COMMENT   = 'Observer task: captures true DAG terminal state using GRAPH_RUN_GROUP_ID'
AS
DECLARE
    v_run_id        STRING;
    v_retry_count   NUMBER DEFAULT 0;
    v_task_count    NUMBER DEFAULT 0;
    v_failed_count  NUMBER DEFAULT 0;
    v_failed_tasks  STRING;
    v_dag_state     STRING;
    v_total_tasks   NUMBER DEFAULT 15;  -- total tasks in this DAG (update if tasks added)
BEGIN

    -- --------------------------------------------------------
    -- Step 1: Get RUN_ID for this DAG execution
    -- GRAPH_RUN_GROUP_ID groups all tasks in one DAG run
    -- This is your BATCH_ID equivalent in Snowflake
    -- --------------------------------------------------------
    SELECT GRAPH_RUN_GROUP_ID
    INTO   :v_run_id
    FROM   TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
    WHERE  NAME = 'TASK_RAW_CUSTOMERS'
    ORDER  BY SCHEDULED_TIME DESC
    LIMIT  1;

    -- --------------------------------------------------------
    -- Step 2: Wait for TASK_HISTORY to reflect completed run
    -- TASK_HISTORY has a lag of ~1-2 minutes after DAG ends
    -- Poll every 30 seconds, max 6 retries = 3 minute timeout
    -- Condition: all expected tasks have a terminal state
    -- --------------------------------------------------------
    WHILE (:v_task_count < :v_total_tasks AND :v_retry_count < 6) DO
        CALL SYSTEM$WAIT(30);   -- pause 30 seconds before checking

        SELECT COUNT(*)
        INTO   :v_task_count
        FROM   TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
        WHERE  GRAPH_RUN_GROUP_ID = :v_run_id
        AND    STATE NOT IN ('SCHEDULED', 'EXECUTING');  -- terminal states only

        SET v_retry_count = :v_retry_count + 1;
    END WHILE;

    -- --------------------------------------------------------
    -- Step 3: Count failed or error-skipped tasks in this run
    -- SKIPPED_DUE_TO_ERROR = downstream task skipped because
    -- an upstream dependency failed
    -- --------------------------------------------------------
    SELECT COUNT(*)
    INTO   :v_failed_count
    FROM   TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
    WHERE  GRAPH_RUN_GROUP_ID = :v_run_id
    AND    STATE IN ('FAILED', 'SKIPPED_DUE_TO_ERROR');

    -- --------------------------------------------------------
    -- Step 4: Capture which tasks failed — for audit notes
    -- --------------------------------------------------------
    SELECT LISTAGG(NAME || ' [' || STATE || ']', ' | ')
    INTO   :v_failed_tasks
    FROM   TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
    WHERE  GRAPH_RUN_GROUP_ID = :v_run_id
    AND    STATE IN ('FAILED', 'SKIPPED_DUE_TO_ERROR');

    -- --------------------------------------------------------
    -- Step 5: Determine true pipeline state
    -- --------------------------------------------------------
    SET v_dag_state = CASE
        WHEN :v_failed_count  = 0 THEN 'PIPELINE_SUCCESS'
        WHEN :v_retry_count  >= 6 THEN 'PIPELINE_UNKNOWN'  -- TASK_HISTORY timeout
        ELSE 'PIPELINE_FAILED'
    END;

    -- --------------------------------------------------------
    -- Step 6: Write to audit log with full context
    -- --------------------------------------------------------
    INSERT INTO CONTROL.PIPELINE_AUDIT_LOG (
        TASK_NAME, LAYER, EVENT, ROWS_AFFECTED, NOTES
    )
    VALUES (
        'TASK_PIPELINE_FINALIZER',
        'SYSTEM',
        :v_dag_state,
        :v_failed_count,
        CASE
            WHEN :v_dag_state = 'PIPELINE_SUCCESS'
                THEN 'All tasks completed successfully. RUN_ID: ' || :v_run_id
            WHEN :v_dag_state = 'PIPELINE_UNKNOWN'
                THEN 'TASK_HISTORY did not reflect full run within timeout. ' ||
                     'Check manually with RUN_ID: ' || :v_run_id
            ELSE 'Failed/skipped tasks: ' || NVL(:v_failed_tasks, 'UNKNOWN') ||
                 ' | To diagnose: query INFORMATION_SCHEMA.TASK_HISTORY ' ||
                 'WHERE GRAPH_RUN_GROUP_ID = ''' || :v_run_id || ''''
        END
    );

END;


-- ============================================================
-- ACTIVATE — Resume in reverse order (leaf → root)
-- Finalizer does NOT need RESUME — activates with root task
-- ============================================================

ALTER TASK CONTROL.TASK_FACT_TRANSACTIONS   RESUME;

ALTER TASK CONTROL.TASK_DIM_CARDS           RESUME;
ALTER TASK CONTROL.TASK_DIM_BRANCHES        RESUME;
ALTER TASK CONTROL.TASK_DIM_ACCOUNTS        RESUME;
ALTER TASK CONTROL.TASK_DIM_CUSTOMERS       RESUME;

ALTER TASK CONTROL.TASK_STG_CARDS           RESUME;
ALTER TASK CONTROL.TASK_STG_BRANCHES        RESUME;
ALTER TASK CONTROL.TASK_STG_TRANSACTIONS    RESUME;
ALTER TASK CONTROL.TASK_STG_ACCOUNTS        RESUME;
ALTER TASK CONTROL.TASK_STG_CUSTOMERS       RESUME;

ALTER TASK CONTROL.TASK_RAW_CARDS           RESUME;
ALTER TASK CONTROL.TASK_RAW_BRANCHES        RESUME;
ALTER TASK CONTROL.TASK_RAW_TRANSACTIONS    RESUME;
ALTER TASK CONTROL.TASK_RAW_ACCOUNTS        RESUME;
ALTER TASK CONTROL.TASK_RAW_CUSTOMERS       RESUME;   -- activates full chain


-- ============================================================
-- MANUAL TRIGGER — test without waiting for CRON
-- ============================================================
-- EXECUTE TASK CONTROL.TASK_RAW_CUSTOMERS;


-- ============================================================
-- SUSPEND — pause entire pipeline (root first, leaf last)
-- ============================================================
-- ALTER TASK CONTROL.TASK_RAW_CUSTOMERS       SUSPEND;
-- ALTER TASK CONTROL.TASK_RAW_ACCOUNTS        SUSPEND;
-- ALTER TASK CONTROL.TASK_RAW_TRANSACTIONS    SUSPEND;
-- ALTER TASK CONTROL.TASK_RAW_BRANCHES        SUSPEND;
-- ALTER TASK CONTROL.TASK_RAW_CARDS           SUSPEND;
-- ALTER TASK CONTROL.TASK_STG_CUSTOMERS       SUSPEND;
-- ALTER TASK CONTROL.TASK_STG_ACCOUNTS        SUSPEND;
-- ALTER TASK CONTROL.TASK_STG_TRANSACTIONS    SUSPEND;
-- ALTER TASK CONTROL.TASK_STG_BRANCHES        SUSPEND;
-- ALTER TASK CONTROL.TASK_STG_CARDS           SUSPEND;
-- ALTER TASK CONTROL.TASK_DIM_CUSTOMERS       SUSPEND;
-- ALTER TASK CONTROL.TASK_DIM_ACCOUNTS        SUSPEND;
-- ALTER TASK CONTROL.TASK_DIM_BRANCHES        SUSPEND;
-- ALTER TASK CONTROL.TASK_DIM_CARDS           SUSPEND;
-- ALTER TASK CONTROL.TASK_FACT_TRANSACTIONS   SUSPEND;


-- ============================================================
-- VERIFY
-- ============================================================
SHOW TASKS IN DATABASE BANKING_DW;


-- ============================================================
-- DIAGNOSE A FAILED RUN — paste RUN_ID from audit log
-- ============================================================
-- Step 1: Get RUN_ID from your audit log
-- SELECT NOTES FROM CONTROL.PIPELINE_AUDIT_LOG
-- WHERE  EVENT IN ('PIPELINE_FAILED', 'PIPELINE_UNKNOWN')
-- ORDER  BY AUDIT_ID DESC LIMIT 1;

-- Step 2: Full task execution trace for that run
-- SELECT NAME, STATE, SCHEDULED_TIME, COMPLETED_TIME, ERROR_MESSAGE
-- FROM   TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
-- WHERE  GRAPH_RUN_GROUP_ID = '<paste_run_id_here>'
-- ORDER  BY SCHEDULED_TIME;

-- Step 3: Deep SQL trace for the failed task
-- SELECT QUERY_TEXT, ERROR_MESSAGE, START_TIME, END_TIME
-- FROM   SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
-- WHERE  START_TIME >= '<task_start_time_from_step2>'
-- ORDER  BY START_TIME;
