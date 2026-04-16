-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : Monitoring
-- SCRIPT   : 02_monitoring_queries.sql
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ------------------------------------------------------------
-- 1. Pipeline State — Latest status per task
-- Your single most important health check view
-- ------------------------------------------------------------
SELECT
    TASK_NAME,
    LAYER,
    MAX(CASE WHEN EVENT = 'STARTED'   THEN LOGGED_AT END) AS STARTED_AT,
    MAX(CASE WHEN EVENT = 'COMPLETED' THEN LOGGED_AT END) AS COMPLETED_AT,
    MAX(CASE WHEN EVENT = 'COMPLETED' THEN ROWS_AFFECTED END) AS ROWS_PROCESSED,
    DATEDIFF(
        SECOND,
        MAX(CASE WHEN EVENT = 'STARTED'   THEN LOGGED_AT END),
        MAX(CASE WHEN EVENT = 'COMPLETED' THEN LOGGED_AT END)
    )                                                      AS DURATION_SECONDS
FROM CONTROL.PIPELINE_AUDIT_LOG
GROUP BY TASK_NAME, LAYER
ORDER BY LAYER, TASK_NAME;


-- ------------------------------------------------------------
-- 2. Task Run History — Snowflake native (most reliable)
-- Always check this first when something looks wrong
-- ------------------------------------------------------------
SELECT
    NAME,
    STATE,
    SCHEDULED_TIME,
    COMPLETED_TIME,
    ERROR_MESSAGE
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
ORDER BY SCHEDULED_TIME DESC
LIMIT 50;


-- ------------------------------------------------------------
-- 3. File Load Control — What files have landed
-- ------------------------------------------------------------
SELECT * FROM CONTROL.FILE_LOAD_CONTROL
ORDER BY LOAD_TIMESTAMP DESC;


-- ------------------------------------------------------------
-- 4. Row Count Snapshot — All layers at a glance
-- Run this to validate data flowed through every layer
-- ------------------------------------------------------------
SELECT 'RAW_CUSTOMERS'              AS TABLE_NAME, COUNT(*) AS ROW_COUNT FROM RAW.RAW_CUSTOMERS         UNION ALL
SELECT 'RAW_ACCOUNTS',                             COUNT(*) FROM RAW.RAW_ACCOUNTS                       UNION ALL
SELECT 'RAW_TRANSACTIONS',                         COUNT(*) FROM RAW.RAW_TRANSACTIONS                   UNION ALL
SELECT 'RAW_BRANCHES',                             COUNT(*) FROM RAW.RAW_BRANCHES                       UNION ALL
SELECT 'RAW_CARDS',                                COUNT(*) FROM RAW.RAW_CARDS                          UNION ALL
SELECT 'STG_CUSTOMERS',                            COUNT(*) FROM STAGING.STG_CUSTOMERS                  UNION ALL
SELECT 'STG_ACCOUNTS',                             COUNT(*) FROM STAGING.STG_ACCOUNTS                   UNION ALL
SELECT 'STG_TRANSACTIONS',                         COUNT(*) FROM STAGING.STG_TRANSACTIONS               UNION ALL
SELECT 'STG_BRANCHES',                             COUNT(*) FROM STAGING.STG_BRANCHES                   UNION ALL
SELECT 'STG_CARDS',                                COUNT(*) FROM STAGING.STG_CARDS                      UNION ALL
SELECT 'DIM_CUSTOMERS (current)',                  COUNT(*) FROM WAREHOUSE.DIM_CUSTOMERS WHERE IS_CURRENT = TRUE UNION ALL
SELECT 'DIM_CUSTOMERS (all versions)',             COUNT(*) FROM WAREHOUSE.DIM_CUSTOMERS                UNION ALL
SELECT 'DIM_ACCOUNTS',                            COUNT(*) FROM WAREHOUSE.DIM_ACCOUNTS                  UNION ALL
SELECT 'DIM_BRANCHES',                            COUNT(*) FROM WAREHOUSE.DIM_BRANCHES                  UNION ALL
SELECT 'DIM_CARDS',                               COUNT(*) FROM WAREHOUSE.DIM_CARDS                     UNION ALL
SELECT 'FACT_TRANSACTIONS',                        COUNT(*) FROM WAREHOUSE.FACT_TRANSACTIONS
ORDER BY TABLE_NAME;


-- ------------------------------------------------------------
-- 5. SCD2 Integrity Check — No duplicate current records
-- Should always return 0 rows. If not, SCD2 logic has a bug.
-- ------------------------------------------------------------
SELECT CUSTOMER_ID, COUNT(*) AS CURRENT_RECORD_COUNT
FROM WAREHOUSE.DIM_CUSTOMERS
WHERE IS_CURRENT = TRUE
GROUP BY CUSTOMER_ID
HAVING COUNT(*) > 1;


-- ------------------------------------------------------------
-- 6. Fact Orphan Check — Transactions with no dim match
-- Should be 0. Orphans = referential integrity problem.
-- ------------------------------------------------------------
SELECT COUNT(*) AS ORPHAN_COUNT
FROM WAREHOUSE.FACT_TRANSACTIONS
WHERE ACCOUNT_KEY  IS NULL
   OR CUSTOMER_KEY IS NULL
   OR BRANCH_KEY   IS NULL;


-- ------------------------------------------------------------
-- 7. Stream State — Are streams empty or do they have data?
-- Useful to check before triggering tasks manually
-- ------------------------------------------------------------
SELECT SYSTEM$STREAM_HAS_DATA('STAGING.STREAM_RAW_CUSTOMERS')    AS CUSTOMERS_PENDING,
       SYSTEM$STREAM_HAS_DATA('STAGING.STREAM_RAW_ACCOUNTS')     AS ACCOUNTS_PENDING,
       SYSTEM$STREAM_HAS_DATA('STAGING.STREAM_RAW_TRANSACTIONS') AS TRANSACTIONS_PENDING,
       SYSTEM$STREAM_HAS_DATA('STAGING.STREAM_RAW_BRANCHES')     AS BRANCHES_PENDING,
       SYSTEM$STREAM_HAS_DATA('STAGING.STREAM_RAW_CARDS')        AS CARDS_PENDING;


-- ------------------------------------------------------------
-- 8. Mart Validation — Quick row counts
-- ------------------------------------------------------------
SELECT 'CUSTOMER_TRANSACTION_SUMMARY' AS MART, COUNT(*) AS ROWS FROM MART.CUSTOMER_TRANSACTION_SUMMARY UNION ALL
SELECT 'BRANCH_PERFORMANCE_SUMMARY',            COUNT(*) FROM MART.BRANCH_PERFORMANCE_SUMMARY           UNION ALL
SELECT 'DAILY_TRANSACTION_TRENDS',              COUNT(*) FROM MART.DAILY_TRANSACTION_TRENDS              UNION ALL
SELECT 'HIGH_VALUE_CUSTOMERS',                  COUNT(*) FROM MART.HIGH_VALUE_CUSTOMERS;
