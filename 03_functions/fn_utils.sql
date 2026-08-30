-- =============================================================================
-- Standalone utility functions used by the ETL and reporting layers.
-- Deterministic where possible so they can be used in function-based indexes
-- and cached by the optimizer.
-- =============================================================================

CREATE OR REPLACE FUNCTION fn_net_amount (
    p_gross        IN NUMBER,
    p_discount_pct IN NUMBER DEFAULT 0
) RETURN NUMBER DETERMINISTIC
IS
    -- Net = gross minus discount, guarding against NULL / out-of-range input.
    l_pct NUMBER := NVL(p_discount_pct, 0);
BEGIN
    IF p_gross IS NULL THEN
        RETURN NULL;
    END IF;

    IF l_pct < 0 OR l_pct > 100 THEN
        RAISE_APPLICATION_ERROR(-20010, 'discount_pct must be between 0 and 100');
    END IF;

    RETURN ROUND(p_gross * (1 - l_pct / 100), 2);
END fn_net_amount;
/

CREATE OR REPLACE FUNCTION fn_date_key (
    p_date IN DATE
) RETURN NUMBER DETERMINISTIC
IS
    -- Surrogate date key in yyyymmdd form.
BEGIN
    RETURN CASE
             WHEN p_date IS NULL THEN NULL
             ELSE TO_NUMBER(TO_CHAR(p_date, 'YYYYMMDD'))
           END;
END fn_date_key;
/

CREATE OR REPLACE FUNCTION fn_fiscal_quarter (
    p_date IN DATE
) RETURN NUMBER DETERMINISTIC
IS
BEGIN
    RETURN CASE WHEN p_date IS NULL THEN NULL
                ELSE TO_NUMBER(TO_CHAR(p_date, 'Q'))
           END;
END fn_fiscal_quarter;
/
