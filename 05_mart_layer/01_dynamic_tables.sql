-- ============================================================
-- PROJECT  : Customer Transaction Intelligence Platform (CTIP)
-- LAYER    : MART
-- SCRIPT   : 01_dynamic_tables.sql
-- ============================================================
-- DESIGN NOTE:
-- Dynamic Tables are the purest expression of state-driven
-- Snowflake thinking. You define WHAT the result should look like.
-- Snowflake tracks WHEN the upstream state changed and refreshes
-- automatically. No Task needed. No schedule to manage.
-- TARGET_LAG = how stale the mart is allowed to be.
-- ============================================================

USE DATABASE BANKING_DW;
USE WAREHOUSE BANKING_WH;

-- ============================================================
-- MART 1: CUSTOMER_TRANSACTION_SUMMARY
-- Business use: Customer activity scoring, segmentation
-- ============================================================
CREATE OR REPLACE DYNAMIC TABLE MART.CUSTOMER_TRANSACTION_SUMMARY
    TARGET_LAG = '1 hour'
    WAREHOUSE  = BANKING_WH
AS
SELECT
    DC.CUSTOMER_ID,
    DC.FIRST_NAME || ' ' || DC.LAST_NAME        AS CUSTOMER_NAME,
    DC.CITY,
    DC.COUNTRY,
    COUNT(FT.TXN_ID)                             AS TOTAL_TRANSACTIONS,
    SUM(FT.AMOUNT)                               AS TOTAL_AMOUNT,
    ROUND(AVG(FT.AMOUNT), 2)                     AS AVG_TRANSACTION_AMOUNT,
    MAX(FT.AMOUNT)                               AS MAX_TRANSACTION_AMOUNT,
    MIN(FT.TXN_DATE)                             AS FIRST_TXN_DATE,
    MAX(FT.TXN_DATE)                             AS LAST_TXN_DATE,
    DATEDIFF(DAY, MAX(FT.TXN_DATE), CURRENT_DATE()) AS DAYS_SINCE_LAST_TXN
FROM WAREHOUSE.FACT_TRANSACTIONS FT
JOIN WAREHOUSE.DIM_ACCOUNTS  DA ON DA.ACCOUNT_KEY  = FT.ACCOUNT_KEY
JOIN WAREHOUSE.DIM_CUSTOMERS DC ON DC.CUSTOMER_KEY = FT.CUSTOMER_KEY
                                AND DC.IS_CURRENT   = TRUE
GROUP BY DC.CUSTOMER_ID, DC.FIRST_NAME, DC.LAST_NAME, DC.CITY, DC.COUNTRY;


-- ============================================================
-- MART 2: BRANCH_PERFORMANCE_SUMMARY
-- Business use: Branch revenue reporting, regional comparison
-- ============================================================
CREATE OR REPLACE DYNAMIC TABLE MART.BRANCH_PERFORMANCE_SUMMARY
    TARGET_LAG = '1 hour'
    WAREHOUSE  = BANKING_WH
AS
SELECT
    DB.BRANCH_ID,
    DB.BRANCH_NAME,
    DB.CITY,
    DB.STATE,
    DB.COUNTRY,
    COUNT(FT.TXN_ID)                AS TOTAL_TRANSACTIONS,
    SUM(FT.AMOUNT)                  AS TOTAL_REVENUE,
    ROUND(AVG(FT.AMOUNT), 2)        AS AVG_TRANSACTION_VALUE,
    COUNT(DISTINCT DA.ACCOUNT_ID)   AS UNIQUE_ACCOUNTS,
    COUNT(DISTINCT DC.CUSTOMER_ID)  AS UNIQUE_CUSTOMERS
FROM WAREHOUSE.FACT_TRANSACTIONS FT
JOIN WAREHOUSE.DIM_ACCOUNTS  DA ON DA.ACCOUNT_KEY  = FT.ACCOUNT_KEY
JOIN WAREHOUSE.DIM_BRANCHES  DB ON DB.BRANCH_KEY   = FT.BRANCH_KEY
JOIN WAREHOUSE.DIM_CUSTOMERS DC ON DC.CUSTOMER_KEY = FT.CUSTOMER_KEY
                                AND DC.IS_CURRENT   = TRUE
GROUP BY DB.BRANCH_ID, DB.BRANCH_NAME, DB.CITY, DB.STATE, DB.COUNTRY;


-- ============================================================
-- MART 3: DAILY_TRANSACTION_TRENDS
-- Business use: Volume trend analysis, anomaly baseline
-- ============================================================
CREATE OR REPLACE DYNAMIC TABLE MART.DAILY_TRANSACTION_TRENDS
    TARGET_LAG = '1 hour'
    WAREHOUSE  = BANKING_WH
AS
SELECT
    FT.TXN_DATE,
    FT.TXN_TYPE,
    FT.CHANNEL,
    COUNT(FT.TXN_ID)                AS TRANSACTION_COUNT,
    SUM(FT.AMOUNT)                  AS TOTAL_AMOUNT,
    ROUND(AVG(FT.AMOUNT), 2)        AS AVG_AMOUNT,
    COUNT(DISTINCT DA.CUSTOMER_ID)  AS UNIQUE_CUSTOMERS
FROM WAREHOUSE.FACT_TRANSACTIONS FT
JOIN WAREHOUSE.DIM_ACCOUNTS DA ON DA.ACCOUNT_KEY = FT.ACCOUNT_KEY
GROUP BY FT.TXN_DATE, FT.TXN_TYPE, FT.CHANNEL
ORDER BY FT.TXN_DATE DESC;


-- ============================================================
-- MART 4: HIGH_VALUE_CUSTOMERS
-- Business use: Premium product targeting, tiering strategy
-- ============================================================
CREATE OR REPLACE DYNAMIC TABLE MART.HIGH_VALUE_CUSTOMERS
    TARGET_LAG = '1 hour'
    WAREHOUSE  = BANKING_WH
AS
SELECT
    DC.CUSTOMER_ID,
    DC.FIRST_NAME || ' ' || DC.LAST_NAME AS CUSTOMER_NAME,
    DC.CITY,
    DC.COUNTRY,
    COUNT(FT.TXN_ID)                     AS TOTAL_TRANSACTIONS,
    SUM(FT.AMOUNT)                       AS LIFETIME_VALUE,
    CASE
        WHEN SUM(FT.AMOUNT) >= 100000 THEN 'PLATINUM'
        WHEN SUM(FT.AMOUNT) >= 50000  THEN 'GOLD'
        WHEN SUM(FT.AMOUNT) >= 10000  THEN 'SILVER'
        ELSE 'STANDARD'
    END                                  AS CUSTOMER_TIER
FROM WAREHOUSE.FACT_TRANSACTIONS FT
JOIN WAREHOUSE.DIM_ACCOUNTS  DA ON DA.ACCOUNT_KEY  = FT.ACCOUNT_KEY
JOIN WAREHOUSE.DIM_CUSTOMERS DC ON DC.CUSTOMER_KEY = FT.CUSTOMER_KEY
                                AND DC.IS_CURRENT   = TRUE
GROUP BY DC.CUSTOMER_ID, DC.FIRST_NAME, DC.LAST_NAME, DC.CITY, DC.COUNTRY
ORDER BY LIFETIME_VALUE DESC;
