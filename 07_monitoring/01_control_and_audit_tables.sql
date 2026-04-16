-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : Control / Monitoring
-- SCRIPT   : 01_control_and_audit_tables.sql
-- VERSION  : V3 — Error capture event type added
-- ============================================================
-- FIXES:
-- [OBS-1] PIPELINE_AUDIT_LOG EVENT column now supports
--         STARTED / COMPLETED / ROWS_EXPIRED / PIPELINE_SUCCESS / PIPELINE_FAILED
--         Finalizer Task writes terminal pipeline state automatically
-- [OBS-2] TASK_HISTORY remains the forensic tool for stack traces.
--         This table is the operational state tracker.
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ------------------------------------------------------------
-- FILE_LOAD_CONTROL
-- Tracks which files have landed in RAW.
-- COPY INTO is idempotent — this gives human-readable load history.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE CONTROL.FILE_LOAD_CONTROL (
    CONTROL_ID      NUMBER AUTOINCREMENT PRIMARY KEY,
    FILE_NAME       STRING      NOT NULL,
    TARGET_TABLE    STRING      NOT NULL,
    ROWS_LOADED     NUMBER      DEFAULT 0,
    LOAD_STATUS     STRING      NOT NULL,   -- SUCCESS / SKIPPED
    LOAD_TIMESTAMP  TIMESTAMP   DEFAULT CURRENT_TIMESTAMP()
);

-- ------------------------------------------------------------
-- PIPELINE_AUDIT_LOG
-- EVENT values:
--   STARTED          → Task began execution
--   COMPLETED        → Task finished successfully
--   ROWS_EXPIRED     → SCD2 specific: records closed this run
--   PIPELINE_SUCCESS → Finalizer: full DAG completed cleanly
--   PIPELINE_FAILED  → Finalizer: one or more tasks failed
--
-- For full error stack traces — query INFORMATION_SCHEMA.TASK_HISTORY
-- This table gives you operational state. TASK_HISTORY gives forensics.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE CONTROL.PIPELINE_AUDIT_LOG (
    AUDIT_ID        NUMBER AUTOINCREMENT PRIMARY KEY,
    TASK_NAME       STRING      NOT NULL,
    LAYER           STRING      NOT NULL,   -- RAW / STAGING / WAREHOUSE / MART / SYSTEM
    EVENT           STRING      NOT NULL,   -- See EVENT values above
    ROWS_AFFECTED   NUMBER      DEFAULT 0,
    LOGGED_AT       TIMESTAMP   DEFAULT CURRENT_TIMESTAMP(),
    NOTES           STRING
);
