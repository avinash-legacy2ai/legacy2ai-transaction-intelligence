-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : RAW
-- SCRIPT   : 01_raw_tables.sql
-- ============================================================
-- DESIGN NOTE:
-- RAW tables are immutable landing tables.
-- No transformation, no cleansing — data lands exactly as-is.
-- METADATA$FILENAME captured to know which file loaded each row.
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;
USE SCHEMA RAW;

CREATE OR REPLACE TABLE RAW.RAW_CUSTOMERS (
    CUSTOMER_ID      STRING,
    FIRST_NAME       STRING,
    LAST_NAME        STRING,
    DOB              DATE,
    CITY             STRING,
    COUNTRY          STRING,
    CREATED_DATE     DATE,
    SOURCE_FILE_NAME STRING,
    LOAD_TIMESTAMP   TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE RAW.RAW_ACCOUNTS (
    ACCOUNT_ID       STRING,
    CUSTOMER_ID      STRING,
    ACCOUNT_TYPE     STRING,
    BRANCH_ID        STRING,
    OPEN_DATE        DATE,
    STATUS           STRING,
    SOURCE_FILE_NAME STRING,
    LOAD_TIMESTAMP   TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE RAW.RAW_TRANSACTIONS (
    TXN_ID           STRING,
    ACCOUNT_ID       STRING,
    TXN_TIMESTAMP    TIMESTAMP,
    TXN_TYPE         STRING,
    AMOUNT           NUMBER(15,2),
    MERCHANT         STRING,
    CHANNEL          STRING,
    SOURCE_FILE_NAME STRING,
    LOAD_TIMESTAMP   TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE RAW.RAW_BRANCHES (
    BRANCH_ID        STRING,
    BRANCH_NAME      STRING,
    CITY             STRING,
    STATE            STRING,
    COUNTRY          STRING,
    SOURCE_FILE_NAME STRING,
    LOAD_TIMESTAMP   TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE RAW.RAW_CARDS (
    CARD_ID          STRING,
    ACCOUNT_ID       STRING,
    CARD_TYPE        STRING,
    ISSUE_DATE       DATE,
    EXPIRY_DATE      DATE,
    STATUS           STRING,
    SOURCE_FILE_NAME STRING,
    LOAD_TIMESTAMP   TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);
