CREATE OR REPLACE PACKAGE BODY pkg_sales_etl AS

    -- Batch size for FORALL chunking of the fact load.
    c_bulk_limit CONSTANT PLS_INTEGER := 500;

    -- --------------------------------------------------------------------- --
    -- Private helpers
    -- --------------------------------------------------------------------- --

    -- Parse the raw staging timestamp string into a DATE.
    FUNCTION parse_ts (p_raw IN VARCHAR2) RETURN DATE IS
    BEGIN
        RETURN TO_DATE(p_raw, 'YYYY-MM-DD HH24:MI:SS');
    EXCEPTION
        WHEN OTHERS THEN
            -- Fall back to a date-only format before giving up.
            RETURN TO_DATE(SUBSTR(p_raw, 1, 10), 'YYYY-MM-DD');
    END parse_ts;

    -- Open a run-log row and return its id. Autonomous so it commits
    -- independently of the caller's transaction.
    FUNCTION start_step (p_step IN VARCHAR2) RETURN NUMBER IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        l_run_id etl_run_log.run_id%TYPE;
    BEGIN
        INSERT INTO etl_run_log (step_name, status)
        VALUES (p_step, 'RUNNING')
        RETURNING run_id INTO l_run_id;
        COMMIT;
        RETURN l_run_id;
    END start_step;

    -- Close a run-log row with the outcome. Autonomous for the same reason.
    PROCEDURE finish_step (
        p_run_id   IN NUMBER,
        p_rows     IN NUMBER,
        p_status   IN VARCHAR2,
        p_error    IN VARCHAR2 DEFAULT NULL
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        UPDATE etl_run_log
           SET finished_at   = SYSTIMESTAMP,
               rows_affected = p_rows,
               status        = p_status,
               error_message = p_error
         WHERE run_id = p_run_id;
        COMMIT;
    END finish_step;

    -- --------------------------------------------------------------------- --
    -- Dimension loads (idempotent upserts)
    -- --------------------------------------------------------------------- --

    PROCEDURE load_dim_customer IS
        l_run_id NUMBER := start_step('load_dim_customer');
    BEGIN
        MERGE INTO dim_customer d
        USING (
            SELECT customer_code,
                   MAX(customer_name)     AS customer_name,
                   MAX(customer_segment)  AS segment
              FROM stg_sales
             WHERE customer_code IS NOT NULL
             GROUP BY customer_code
        ) s
        ON (d.customer_code = s.customer_code)
        WHEN MATCHED THEN
            UPDATE SET d.customer_name = s.customer_name,
                       d.segment       = s.segment,
                       d.updated_at    = SYSDATE
        WHEN NOT MATCHED THEN
            INSERT (customer_code, customer_name, segment)
            VALUES (s.customer_code, s.customer_name, s.segment);

        finish_step(l_run_id, SQL%ROWCOUNT, 'SUCCESS');
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            finish_step(l_run_id, NULL, 'FAILED', SQLERRM);
            RAISE;
    END load_dim_customer;

    PROCEDURE load_dim_product IS
        l_run_id NUMBER := start_step('load_dim_product');
    BEGIN
        MERGE INTO dim_product d
        USING (
            SELECT product_sku,
                   MAX(product_name)     AS product_name,
                   MAX(product_category) AS category
              FROM stg_sales
             WHERE product_sku IS NOT NULL
             GROUP BY product_sku
        ) s
        ON (d.product_sku = s.product_sku)
        WHEN MATCHED THEN
            UPDATE SET d.product_name = s.product_name,
                       d.category     = s.category,
                       d.updated_at   = SYSDATE
        WHEN NOT MATCHED THEN
            INSERT (product_sku, product_name, category)
            VALUES (s.product_sku, s.product_name, s.category);

        finish_step(l_run_id, SQL%ROWCOUNT, 'SUCCESS');
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            finish_step(l_run_id, NULL, 'FAILED', SQLERRM);
            RAISE;
    END load_dim_product;

    PROCEDURE load_dim_date IS
        l_run_id NUMBER := start_step('load_dim_date');
    BEGIN
        MERGE INTO dim_date d
        USING (
            SELECT DISTINCT
                   fn_date_key(parse_ts(order_ts))              AS date_key,
                   TRUNC(parse_ts(order_ts))                    AS calendar_date
              FROM stg_sales
             WHERE order_ts IS NOT NULL
        ) s
        ON (d.date_key = s.date_key)
        WHEN NOT MATCHED THEN
            INSERT (date_key, calendar_date, year, quarter, month,
                    month_name, day, is_weekend)
            VALUES (
                s.date_key,
                s.calendar_date,
                EXTRACT(YEAR  FROM s.calendar_date),
                fn_fiscal_quarter(s.calendar_date),
                EXTRACT(MONTH FROM s.calendar_date),
                TRIM(TO_CHAR(s.calendar_date, 'Month')),
                EXTRACT(DAY   FROM s.calendar_date),
                CASE WHEN TO_CHAR(s.calendar_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')
                          IN ('SAT', 'SUN') THEN 'Y' ELSE 'N' END
            );

        finish_step(l_run_id, SQL%ROWCOUNT, 'SUCCESS');
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            finish_step(l_run_id, NULL, 'FAILED', SQLERRM);
            RAISE;
    END load_dim_date;

    -- --------------------------------------------------------------------- --
    -- Fact load: set-based read via BULK COLLECT, chunked FORALL insert
    -- with SAVE EXCEPTIONS so one bad row does not abort the whole batch.
    -- --------------------------------------------------------------------- --

    PROCEDURE load_fact_sales IS
        l_run_id NUMBER := start_step('load_fact_sales');

        CURSOR c_src IS
            SELECT s.order_id,
                   c.customer_key,
                   p.product_key,
                   fn_date_key(parse_ts(s.order_ts))            AS date_key,
                   s.quantity,
                   ROUND(s.quantity * s.unit_price, 2)          AS gross_amount,
                   ROUND(s.quantity * s.unit_price
                         * NVL(s.discount_pct, 0) / 100, 2)     AS discount_amount,
                   fn_net_amount(s.quantity * s.unit_price,
                                 s.discount_pct)                AS net_amount
              FROM stg_sales s
              JOIN dim_customer c ON c.customer_code = s.customer_code
              JOIN dim_product  p ON p.product_sku   = s.product_sku;

        TYPE t_fact_tab IS TABLE OF c_src%ROWTYPE;
        l_batch      t_fact_tab;
        l_total_rows NUMBER := 0;
        l_dml_errors EXCEPTION;
        PRAGMA EXCEPTION_INIT(l_dml_errors, -24381);  -- FORALL SAVE EXCEPTIONS
    BEGIN
        -- Full refresh of the fact for this demo mart.
        EXECUTE IMMEDIATE 'TRUNCATE TABLE fact_sales';

        OPEN c_src;
        LOOP
            FETCH c_src BULK COLLECT INTO l_batch LIMIT c_bulk_limit;
            EXIT WHEN l_batch.COUNT = 0;

            BEGIN
                FORALL i IN 1 .. l_batch.COUNT SAVE EXCEPTIONS
                    INSERT INTO fact_sales (
                        order_id, customer_key, product_key, date_key,
                        quantity, gross_amount, discount_amount, net_amount
                    ) VALUES (
                        l_batch(i).order_id,
                        l_batch(i).customer_key,
                        l_batch(i).product_key,
                        l_batch(i).date_key,
                        l_batch(i).quantity,
                        l_batch(i).gross_amount,
                        l_batch(i).discount_amount,
                        l_batch(i).net_amount
                    );
            EXCEPTION
                WHEN l_dml_errors THEN
                    -- Log each rejected row but keep loading the good ones.
                    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                        finish_step(
                            start_step('load_fact_sales.reject'),
                            NULL,
                            'FAILED',
                            'row ' || SQL%BULK_EXCEPTIONS(j).ERROR_INDEX
                            || ': ' || SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE)
                        );
                    END LOOP;
            END;

            l_total_rows := l_total_rows + l_batch.COUNT;
        END LOOP;
        CLOSE c_src;

        finish_step(l_run_id, l_total_rows, 'SUCCESS');
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_src%ISOPEN THEN
                CLOSE c_src;
            END IF;
            ROLLBACK;
            finish_step(l_run_id, NULL, 'FAILED', SQLERRM);
            RAISE;
    END load_fact_sales;

    -- --------------------------------------------------------------------- --
    -- Orchestration
    -- --------------------------------------------------------------------- --

    PROCEDURE run_full_load IS
    BEGIN
        load_dim_customer;
        load_dim_product;
        load_dim_date;
        load_fact_sales;
    END run_full_load;

    FUNCTION get_last_status (p_step IN VARCHAR2) RETURN VARCHAR2 IS
        l_status etl_run_log.status%TYPE;
    BEGIN
        SELECT status
          INTO l_status
          FROM (
              SELECT status
                FROM etl_run_log
               WHERE step_name = p_step
               ORDER BY started_at DESC
          )
         WHERE ROWNUM = 1;
        RETURN l_status;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'UNKNOWN';
    END get_last_status;

END pkg_sales_etl;
/
