-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : WAREHOUSE
-- SCRIPT   : 01_dimension_and_fact_tables.sql
-- ============================================================
-- DESIGN NOTE:
-- DIM_CUSTOMERS  → SCD Type 2. History preserved via IS_CURRENT flag.
-- DIM_ACCOUNTS   → SCD Type 1. Overwrite. No history needed.
-- DIM_BRANCHES   → SCD Type 1. Overwrite. Branch state = current state.
-- DIM_CARDS      → SCD Type 1. Overwrite. Card status always current.
-- FACT_TRANSACTIONS → Append only. Transactions are immutable events.
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ------------------------------------------------------------
-- DIM_CUSTOMERS (SCD Type 2)
-- Why SCD2: "Where did this customer live when the transaction
-- happened?" — history matters for accurate reporting.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE WAREHOUSE.DIM_CUSTOMERS (
    CUSTOMER_KEY    NUMBER AUTOINCREMENT PRIMARY KEY,
    CUSTOMER_ID     STRING      NOT NULL,
    FIRST_NAME      STRING,
    LAST_NAME       STRING,
    DOB             DATE,
    CITY            STRING,
    COUNTRY         STRING,
    EFF_START_DATE  DATE        NOT NULL,
    EFF_END_DATE    DATE,
    IS_CURRENT      BOOLEAN     NOT NULL DEFAULT TRUE
);

-- ------------------------------------------------------------
-- DIM_ACCOUNTS (SCD Type 1)
-- Why SCD1: Account type/status changes don't need history.
-- Business reports on current account state only.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE WAREHOUSE.DIM_ACCOUNTS (
    ACCOUNT_KEY     NUMBER AUTOINCREMENT PRIMARY KEY,
    ACCOUNT_ID      STRING      NOT NULL UNIQUE,
    CUSTOMER_ID     STRING,
    ACCOUNT_TYPE    STRING,
    BRANCH_ID       STRING,
    OPEN_DATE       DATE,
    STATUS          STRING
);

-- ------------------------------------------------------------
-- DIM_BRANCHES (SCD Type 1)
-- Why SCD1: Branch location/name changes — overwrite is fine.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE WAREHOUSE.DIM_BRANCHES (
    BRANCH_KEY      NUMBER AUTOINCREMENT PRIMARY KEY,
    BRANCH_ID       STRING      NOT NULL UNIQUE,
    BRANCH_NAME     STRING,
    CITY            STRING,
    STATE           STRING,
    COUNTRY         STRING
);

-- ------------------------------------------------------------
-- DIM_CARDS (SCD Type 1)
-- Why SCD1: Card status (active/expired) — always current state.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE WAREHOUSE.DIM_CARDS (
    CARD_KEY        NUMBER AUTOINCREMENT PRIMARY KEY,
    CARD_ID         STRING      NOT NULL UNIQUE,
    ACCOUNT_ID      STRING,
    CARD_TYPE       STRING,
    ISSUE_DATE      DATE,
    EXPIRY_DATE     DATE,
    STATUS          STRING
);

-- ------------------------------------------------------------
-- FACT_TRANSACTIONS (Append Only)
-- Why append-only: Transactions are immutable financial events.
-- Surrogate keys link to dimension tables.
-- QUALIFY in load task ensures no duplicate TXN_IDs.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE WAREHOUSE.FACT_TRANSACTIONS (
    TXN_KEY         NUMBER AUTOINCREMENT PRIMARY KEY,
    TXN_ID          STRING      NOT NULL UNIQUE,
    ACCOUNT_KEY     NUMBER,
    CUSTOMER_KEY    NUMBER,
    BRANCH_KEY      NUMBER,
    CARD_KEY        NUMBER,
    TXN_TIMESTAMP   TIMESTAMP,
    TXN_DATE        DATE,
    TXN_TYPE        STRING,
    AMOUNT          NUMBER(15,2),
    MERCHANT        STRING,
    CHANNEL         STRING,
    LOAD_TIMESTAMP  TIMESTAMP   DEFAULT CURRENT_TIMESTAMP()
);
