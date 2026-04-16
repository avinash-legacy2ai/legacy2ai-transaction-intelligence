-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : Ingestion Setup
-- SCRIPT   : 02_stage_and_fileformat.sql
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;
USE SCHEMA RAW;

-- FILE FORMAT
-- Single reusable format for all CSV source files
CREATE OR REPLACE FILE FORMAT RAW.CSV_FORMAT
    TYPE              = 'CSV'
    FIELD_DELIMITER   = ','
    SKIP_HEADER       = 1
    NULL_IF           = ('NULL', 'null', '')
    EMPTY_FIELD_AS_NULL = TRUE
    TRIM_SPACE        = TRUE
    COMMENT = 'Standard CSV format for all CTIP source files';

-- INTERNAL STAGE
-- Simulates S3 landing zone. In production, replace with
-- external stage pointing to S3/Azure/GCS bucket.
CREATE STAGE IF NOT EXISTS RAW.BANKING_INTERNAL_STAGE
    FILE_FORMAT = RAW.CSV_FORMAT
    COMMENT = 'Landing zone for all CTIP source CSV files';

-- ============================================================
-- UPLOAD FILES via SnowSQL CLI (run from your terminal)
-- snowsql -a <account> -u <user>
-- PUT 'file:///path/to/customers.csv'    @RAW.BANKING_INTERNAL_STAGE AUTO_COMPRESS=FALSE;
-- PUT 'file:///path/to/accounts.csv'     @RAW.BANKING_INTERNAL_STAGE AUTO_COMPRESS=FALSE;
-- PUT 'file:///path/to/transactions.csv' @RAW.BANKING_INTERNAL_STAGE AUTO_COMPRESS=FALSE;
-- PUT 'file:///path/to/branches.csv'     @RAW.BANKING_INTERNAL_STAGE AUTO_COMPRESS=FALSE;
-- PUT 'file:///path/to/cards.csv'        @RAW.BANKING_INTERNAL_STAGE AUTO_COMPRESS=FALSE;
-- ============================================================

-- VERIFY
LIST @RAW.BANKING_INTERNAL_STAGE;
