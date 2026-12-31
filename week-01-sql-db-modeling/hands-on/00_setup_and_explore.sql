-- Week 1 · Day 2 (Nov 26): set up a revision database from Snowflake sample data, then explore.
-- SNOWFLAKE_SAMPLE_DATA is a read-only shared database, so copy what you need into your own.

-- 1) Cheap compute: extra-small warehouse that suspends after 60 s idle (protects trial credits)
USE ROLE SYSADMIN;
CREATE WAREHOUSE IF NOT EXISTS WH_REVISION
  WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE;
USE WAREHOUSE WH_REVISION;

-- 2) Your own database with layers you'll reuse all revision
CREATE DATABASE IF NOT EXISTS REVISION;
CREATE SCHEMA IF NOT EXISTS REVISION.RAW;     -- copies of the source (bronze)
CREATE SCHEMA IF NOT EXISTS REVISION.MODEL;   -- your star schema (gold)

-- 3) Copy TPC-H scale factor 1 (~6M line items; small enough for XSMALL)
CREATE OR REPLACE TABLE REVISION.RAW.REGION   AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.REGION;
CREATE OR REPLACE TABLE REVISION.RAW.NATION   AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.NATION;
CREATE OR REPLACE TABLE REVISION.RAW.CUSTOMER AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.CUSTOMER;
CREATE OR REPLACE TABLE REVISION.RAW.SUPPLIER AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.SUPPLIER;
CREATE OR REPLACE TABLE REVISION.RAW.PART     AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.PART;
CREATE OR REPLACE TABLE REVISION.RAW.PARTSUPP AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.PARTSUPP;
CREATE OR REPLACE TABLE REVISION.RAW.ORDERS   AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.ORDERS;
CREATE OR REPLACE TABLE REVISION.RAW.LINEITEM AS SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.LINEITEM;

-- 4) Explore: row counts
SELECT 'CUSTOMER' t, COUNT(*) c FROM REVISION.RAW.CUSTOMER UNION ALL
SELECT 'ORDERS',     COUNT(*) FROM REVISION.RAW.ORDERS   UNION ALL
SELECT 'LINEITEM',   COUNT(*) FROM REVISION.RAW.LINEITEM;

-- 5) Prove a grain: if this returns zero rows, (L_ORDERKEY, L_LINENUMBER) is unique
SELECT L_ORDERKEY, L_LINENUMBER, COUNT(*)
FROM REVISION.RAW.LINEITEM
GROUP BY 1, 2
HAVING COUNT(*) > 1;

-- 6) Compare with a model that is ALREADY dimensional: TPC-DS (read-only, just look)
-- SHOW TABLES IN SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL;
-- DESCRIBE TABLE SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL.STORE_SALES;
-- Do NOT SELECT * or COUNT(*) on TPC-DS SF10TCL tables: they are huge. Use LIMIT 10.

SHOW TABLES IN SCHEMA SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL;
DESC TABLE SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL.STORE_SALES;
SELECT * FROM SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL.CALL_CENTER LIMIT 10;


-- Re-create SCD2 history (so the snapshot has more than one version)
use role sysadmin;
update revision.raw.customer set c_acctbal = -250.00 where c_custkey = 1;  -- Standard -> High risk
update revision.raw.customer set c_acctbal = 9500.00 where c_custkey = 2;  -- Standard -> Preferred
update revision.raw.customer set c_acctbal = 5000.00 where c_custkey = 3;  -- control: stays Preferred

select * from revision.raw.customer where c_custkey = 3;

-- select count(*) from revision.marts.fct_order_line;
-- select count(*) from revision.raw.lineitem;