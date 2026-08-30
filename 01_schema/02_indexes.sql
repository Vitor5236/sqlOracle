-- Indexes supporting the star-schema join and typical reporting filters.
-- (Foreign-key columns are indexed to avoid table-level locks on the parent
--  and to speed up star joins.)

CREATE INDEX ix_fact_customer_key ON fact_sales (customer_key);
CREATE INDEX ix_fact_product_key  ON fact_sales (product_key);
CREATE INDEX ix_fact_date_key     ON fact_sales (date_key);
CREATE INDEX ix_fact_order_id     ON fact_sales (order_id);

CREATE INDEX ix_dim_date_ym       ON dim_date (year, month);
CREATE INDEX ix_etl_log_step      ON etl_run_log (step_name, started_at);
CREATE INDEX ix_audit_table_time  ON audit_log (table_name, changed_at);
