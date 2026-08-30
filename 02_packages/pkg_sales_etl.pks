-- =============================================================================
-- Package: pkg_sales_etl
-- Purpose: load the sales data mart from staging into the dimensional model.
--
-- Design notes
--   * Dimensions are upserted with MERGE (idempotent re-runs).
--   * The fact is loaded with BULK COLLECT + FORALL ... SAVE EXCEPTIONS.
--   * Every step is timed and logged to etl_run_log via an autonomous
--     transaction, so the run log survives even if the step is rolled back.
-- =============================================================================

CREATE OR REPLACE PACKAGE pkg_sales_etl AS

    -- Load individual layers (exposed for partial re-runs / testing).
    PROCEDURE load_dim_customer;
    PROCEDURE load_dim_product;
    PROCEDURE load_dim_date;
    PROCEDURE load_fact_sales;

    -- Orchestrate the full load in dependency order.
    PROCEDURE run_full_load;

    -- Return the status of the most recent run of a given step.
    FUNCTION get_last_status (p_step IN VARCHAR2) RETURN VARCHAR2;

END pkg_sales_etl;
/
