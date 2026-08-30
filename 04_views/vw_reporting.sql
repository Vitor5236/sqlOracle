-- =============================================================================
-- Reporting views over the star schema. These are what a BI tool or analyst
-- would query — the fact/dim joins are encapsulated here.
-- =============================================================================

CREATE OR REPLACE VIEW vw_sales_by_month AS
SELECT d.year,
       d.month,
       d.month_name,
       COUNT(*)                       AS order_lines,
       SUM(f.quantity)                AS total_quantity,
       SUM(f.gross_amount)            AS gross_amount,
       SUM(f.discount_amount)         AS discount_amount,
       SUM(f.net_amount)              AS net_amount
  FROM fact_sales f
  JOIN dim_date   d ON d.date_key = f.date_key
 GROUP BY d.year, d.month, d.month_name
 ORDER BY d.year, d.month;

CREATE OR REPLACE VIEW vw_top_customers AS
SELECT c.customer_code,
       c.customer_name,
       c.segment,
       COUNT(DISTINCT f.order_id)     AS orders,
       SUM(f.net_amount)              AS net_revenue
  FROM fact_sales   f
  JOIN dim_customer c ON c.customer_key = f.customer_key
 GROUP BY c.customer_code, c.customer_name, c.segment
 ORDER BY net_revenue DESC;

CREATE OR REPLACE VIEW vw_category_performance AS
SELECT p.category,
       COUNT(*)                       AS order_lines,
       SUM(f.quantity)                AS total_quantity,
       ROUND(AVG(f.net_amount), 2)    AS avg_net_amount,
       SUM(f.net_amount)              AS net_revenue
  FROM fact_sales  f
  JOIN dim_product p ON p.product_key = f.product_key
 GROUP BY p.category
 ORDER BY net_revenue DESC;
