-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : STAGING
-- SCRIPT   : 01_staging_tables_and_streams.sql
-- ============================================================
-- DESIGN NOTE:
-- Streams are the state detectors of this pipeline.
-- A Stream answers one question: "Has anything new arrived
-- in this RAW table since I last consumed it?"
-- Tasks check SYSTEM$STREAM_HAS_DATA() before running —
-- this ensures Tasks only fire when there is actual work to do.
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ------------------------------------------------------------
-- STREAMS on RAW tables
-- Each stream tracks the delta (new inserts) on its source.
-- Once a Task consumes the stream, offset advances automatically.
-- ------------------------------------------------------------
CREATE OR REPLACE STREAM STAGING.STREAM_RAW_CUSTOMERS    ON TABLE RAW.RAW_CUSTOMERS    APPEND_ONLY = TRUE;
CREATE OR REPLACE STREAM STAGING.STREAM_RAW_ACCOUNTS     ON TABLE RAW.RAW_ACCOUNTS     APPEND_ONLY = TRUE;
CREATE OR REPLACE STREAM STAGING.STREAM_RAW_TRANSACTIONS ON TABLE RAW.RAW_TRANSACTIONS APPEND_ONLY = TRUE;
CREATE OR REPLACE STREAM STAGING.STREAM_RAW_BRANCHES     ON TABLE RAW.RAW_BRANCHES     APPEND_ONLY = TRUE;
CREATE OR REPLACE STREAM STAGING.STREAM_RAW_CARDS        ON TABLE RAW.RAW_CARDS        APPEND_ONLY = TRUE;

-- ------------------------------------------------------------
-- STAGING TABLES
-- Cleansed, typed, standardised. Ready for DIM/FACT loading.
-- TXN_DATE derived from TXN_TIMESTAMP — useful for date joins.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE STAGING.STG_CUSTOMERS (
    CUSTOMER_ID     STRING,
    FIRST_NAME      STRING,
    LAST_NAME       STRING,
    DOB             DATE,
    CITY            STRING,
    COUNTRY         STRING,
    CREATED_DATE    DATE,
    LOAD_TIMESTAMP  TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE STAGING.STG_ACCOUNTS (
    ACCOUNT_ID      STRING,
    CUSTOMER_ID     STRING,
    ACCOUNT_TYPE    STRING,
    BRANCH_ID       STRING,
    OPEN_DATE       DATE,
    STATUS          STRING,
    LOAD_TIMESTAMP  TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE STAGING.STG_TRANSACTIONS (
    TXN_ID          STRING,
    ACCOUNT_ID      STRING,
    TXN_TIMESTAMP   TIMESTAMP,
    TXN_DATE        DATE,
    TXN_TYPE        STRING,
    AMOUNT          NUMBER(15,2),
    MERCHANT        STRING,
    CHANNEL         STRING,
    LOAD_TIMESTAMP  TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE STAGING.STG_BRANCHES (
    BRANCH_ID       STRING,
    BRANCH_NAME     STRING,
    CITY            STRING,
    STATE           STRING,
    COUNTRY         STRING,
    LOAD_TIMESTAMP  TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE STAGING.STG_CARDS (
    CARD_ID         STRING,
    ACCOUNT_ID      STRING,
    CARD_TYPE       STRING,
    ISSUE_DATE      DATE,
    EXPIRY_DATE     DATE,
    STATUS          STRING,
    LOAD_TIMESTAMP  TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);
