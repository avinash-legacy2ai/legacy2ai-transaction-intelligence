-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- VERSION  : V2 - Pure Snowflake | No Stored Procedures
-- LAYER    : Environment Setup
-- SCRIPT   : 01_environment_setup.sql
-- AUTHOR   : Avinash
-- PHILOSOPHY: State-driven pipeline. Tasks react to stream states.
--             No procedural wrappers. Clean, modern Snowflake.
-- ============================================================

-- DATABASE
CREATE DATABASE IF NOT EXISTS BANKING_DW;
USE DATABASE BANKING_DW;

-- SCHEMAS
CREATE SCHEMA IF NOT EXISTS RAW;        -- Immutable landing layer
CREATE SCHEMA IF NOT EXISTS STAGING;    -- Cleansed and typed data
CREATE SCHEMA IF NOT EXISTS WAREHOUSE;  -- Dimensions + Facts
CREATE SCHEMA IF NOT EXISTS MART;       -- Analytics (Dynamic Tables)
CREATE SCHEMA IF NOT EXISTS CONTROL;    -- Audit + control metadata

-- WAREHOUSE
CREATE WAREHOUSE IF NOT EXISTS BANKING_WH
    WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND   = 60
    AUTO_RESUME    = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Compute warehouse for CTIP pipeline';

USE WAREHOUSE BANKING_WH;

-- ROLES
CREATE ROLE IF NOT EXISTS DATA_ENGINEER;
CREATE ROLE IF NOT EXISTS ANALYST;

-- GRANTS
GRANT USAGE  ON WAREHOUSE BANKING_WH              TO ROLE DATA_ENGINEER;
GRANT USAGE  ON DATABASE  BANKING_DW              TO ROLE DATA_ENGINEER;
GRANT ALL    ON ALL SCHEMAS IN DATABASE BANKING_DW TO ROLE DATA_ENGINEER;

GRANT USAGE  ON WAREHOUSE BANKING_WH              TO ROLE ANALYST;
GRANT USAGE  ON DATABASE  BANKING_DW              TO ROLE ANALYST;
GRANT SELECT ON ALL TABLES IN SCHEMA BANKING_DW.MART TO ROLE ANALYST;

-- ============================================================
-- NAMING CONVENTIONS
-- RAW tables     : RAW_<entity>
-- STG tables     : STG_<entity>
-- Streams        : STREAM_RAW_<entity>
-- Dimensions     : DIM_<entity>
-- Facts          : FACT_<entity>
-- Dynamic Tables : MART_<purpose>
-- Tasks          : TASK_<layer>_<entity>
-- ============================================================
