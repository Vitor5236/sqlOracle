-- Run the full ETL and inspect the results. Intended for SQL*Plus / SQLcl.
SET SERVEROUTPUT ON

BEGIN
    pkg_sales_etl.run_full_load;
END;
/

PROMPT ===== ETL run log =====
SELECT step_name, status, rows_affected,
       TO_CHAR(started_at, 'HH24:MI:SS') AS started
  FROM etl_run_log
 ORDER BY run_id;

PROMPT ===== Sales by month =====
SELECT * FROM vw_sales_by_month;

PROMPT ===== Top customers =====
SELECT * FROM vw_top_customers;

PROMPT ===== Category performance =====
SELECT * FROM vw_category_performance;

PROMPT ===== Last fact-load status (via API) =====
SELECT pkg_sales_etl.get_last_status('load_fact_sales') AS fact_status FROM dual;
