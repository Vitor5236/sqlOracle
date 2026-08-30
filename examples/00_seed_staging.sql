-- Sample source data for the staging table, so the ETL can be run end-to-end.
-- In real life this is populated by an external load (SQL*Loader, external
-- table, GoldenGate, etc.); here we insert a handful of representative rows.

TRUNCATE TABLE stg_sales;

INSERT INTO stg_sales (order_id, order_ts, customer_code, customer_name, customer_segment,
                       product_sku, product_name, product_category, quantity, unit_price, discount_pct, load_batch_id)
VALUES ('ORD-1001', '2026-06-01 09:15:00', 'CUST-01', 'Acme Industrial',   'Enterprise',
        'SKU-100', 'Compressor 5HP',     'Equipment', 2, 4500.00, 10, 1);

INSERT INTO stg_sales (order_id, order_ts, customer_code, customer_name, customer_segment,
                       product_sku, product_name, product_category, quantity, unit_price, discount_pct, load_batch_id)
VALUES ('ORD-1002', '2026-06-01 14:40:00', 'CUST-02', 'Bright Facilities', 'SMB',
        'SKU-200', 'Maintenance Plan A', 'Service',   1,  899.90,  0, 1);

INSERT INTO stg_sales (order_id, order_ts, customer_code, customer_name, customer_segment,
                       product_sku, product_name, product_category, quantity, unit_price, discount_pct, load_batch_id)
VALUES ('ORD-1003', '2026-06-02 11:05:00', 'CUST-01', 'Acme Industrial',   'Enterprise',
        'SKU-300', 'Filter Kit',         'Parts',     10,  120.00,  5, 1);

INSERT INTO stg_sales (order_id, order_ts, customer_code, customer_name, customer_segment,
                       product_sku, product_name, product_category, quantity, unit_price, discount_pct, load_batch_id)
VALUES ('ORD-1004', '2026-06-03 16:20:00', 'CUST-03', 'Cedar Retail',      'SMB',
        'SKU-100', 'Compressor 5HP',     'Equipment', 1, 4500.00,  0, 1);

INSERT INTO stg_sales (order_id, order_ts, customer_code, customer_name, customer_segment,
                       product_sku, product_name, product_category, quantity, unit_price, discount_pct, load_batch_id)
VALUES ('ORD-1005', '2026-06-03 10:00:00', 'CUST-02', 'Bright Facilities', 'SMB',
        'SKU-300', 'Filter Kit',         'Parts',     4,  120.00, 15, 1);

COMMIT;
