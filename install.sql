-- One-shot installer for SQL*Plus / SQLcl. Run from the repository root:
--   sqlplus user/pass@db @install.sql
-- Creates the schema objects, then loads sample data and runs the ETL.

SET DEFINE OFF
SET SERVEROUTPUT ON

PROMPT === 1/6 tables ===
@@01_schema/01_tables.sql
PROMPT === 2/6 indexes ===
@@01_schema/02_indexes.sql
PROMPT === 3/6 functions ===
@@03_functions/fn_utils.sql
PROMPT === 4/6 package ===
@@02_packages/pkg_sales_etl.pks
@@02_packages/pkg_sales_etl.pkb
PROMPT === 5/6 views + triggers ===
@@04_views/vw_reporting.sql
@@05_triggers/trg_dim_customer_audit.sql
PROMPT === 6/6 seed + run ===
@@examples/00_seed_staging.sql
@@examples/10_run_etl.sql

PROMPT === Done ===
