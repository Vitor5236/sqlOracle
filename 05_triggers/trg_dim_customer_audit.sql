-- =============================================================================
-- Row-level audit trigger on dim_customer. Captures every insert/update/delete
-- into audit_log, recording the operation, the business key and a short diff.
-- =============================================================================

CREATE OR REPLACE TRIGGER trg_dim_customer_audit
    AFTER INSERT OR UPDATE OR DELETE ON dim_customer
    FOR EACH ROW
DECLARE
    l_operation audit_log.operation%TYPE;
    l_key       audit_log.record_key%TYPE;
    l_details   audit_log.details%TYPE;
BEGIN
    IF INSERTING THEN
        l_operation := 'INSERT';
        l_key       := :NEW.customer_code;
        l_details   := 'name=' || :NEW.customer_name || '; segment=' || :NEW.segment;
    ELSIF UPDATING THEN
        l_operation := 'UPDATE';
        l_key       := :NEW.customer_code;
        l_details   := 'name: ' || :OLD.customer_name || ' -> ' || :NEW.customer_name
                    || '; segment: ' || :OLD.segment || ' -> ' || :NEW.segment;
    ELSE
        l_operation := 'DELETE';
        l_key       := :OLD.customer_code;
        l_details   := 'deleted name=' || :OLD.customer_name;
    END IF;

    INSERT INTO audit_log (table_name, operation, record_key, details)
    VALUES ('DIM_CUSTOMER', l_operation, l_key, l_details);
END;
/
