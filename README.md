# Oracle PL/SQL — Sales Data Mart & ETL

> A compact but complete **Oracle PL/SQL** project: an end-to-end ETL that loads
> a **star-schema sales data mart** from a staging table, showcasing the
> patterns I use day to day on Oracle — packages, `MERGE` upserts, `BULK
> COLLECT` / `FORALL … SAVE EXCEPTIONS`, autonomous-transaction logging,
> deterministic functions, reporting views and an audit trigger.

<p>
  <img src="https://img.shields.io/badge/Oracle-F80000?style=flat-square&logo=oracle&logoColor=white"/>
  <img src="https://img.shields.io/badge/PL%2FSQL-F80000?style=flat-square&logo=oracle&logoColor=white"/>
  <img src="https://img.shields.io/badge/SQL-4479A1?style=flat-square"/>
</p>

> [!NOTE]
> **Personal / portfolio project** demonstrating Oracle PL/SQL technique.
> It targets **Oracle Database 19c+** and needs a running Oracle instance to
> execute (e.g. Oracle XE / a free ADB). The SQL is written to run as-is.

---

## The data mart

A classic Kimball-style star schema for sales analytics:

```mermaid
erDiagram
    DIM_CUSTOMER ||--o{ FACT_SALES : "customer_key"
    DIM_PRODUCT  ||--o{ FACT_SALES : "product_key"
    DIM_DATE     ||--o{ FACT_SALES : "date_key"
    FACT_SALES {
        number sale_id PK
        number customer_key FK
        number product_key FK
        number date_key FK
        number quantity
        number gross_amount
        number discount_amount
        number net_amount
    }
    DIM_CUSTOMER {
        number customer_key PK
        varchar customer_code
        varchar customer_name
        varchar segment
    }
    DIM_PRODUCT {
        number product_key PK
        varchar product_sku
        varchar product_name
        varchar category
    }
    DIM_DATE {
        number date_key PK
        date calendar_date
        number year
        number quarter
        number month
    }
```

## ETL flow

```
stg_sales  ──►  dim_customer / dim_product / dim_date  ──►  fact_sales
   (raw)              (MERGE upserts)                    (BULK COLLECT + FORALL)
```

Every step is timed and written to `etl_run_log` through an **autonomous
transaction**, so the run log persists even when a failing step is rolled back.

## PL/SQL patterns demonstrated

| Pattern | Where |
|---------|-------|
| **Packaged API** (spec + body) | `02_packages/pkg_sales_etl.*` |
| **`MERGE` upserts** (idempotent dim loads) | `load_dim_customer`, `load_dim_product`, `load_dim_date` |
| **`BULK COLLECT` + `FORALL … SAVE EXCEPTIONS`** | `load_fact_sales` (chunked, row-level error capture) |
| **Autonomous-transaction logging** | `start_step` / `finish_step` |
| **Exception handling + `RAISE_APPLICATION_ERROR`** | throughout + `fn_net_amount` |
| **Deterministic functions** | `03_functions/fn_utils.sql` |
| **Row-level audit trigger** (`:OLD`/`:NEW`) | `05_triggers/trg_dim_customer_audit.sql` |
| **Reporting views over the star schema** | `04_views/vw_reporting.sql` |
| **Identity keys, constraints, FK indexing** | `01_schema/` |

## Repository structure

```
sqlOracle/
├── install.sql              # one-shot installer (SQL*Plus / SQLcl)
├── 01_schema/               # tables, constraints, indexes
├── 02_packages/             # pkg_sales_etl (spec + body) — the ETL engine
├── 03_functions/            # deterministic utility functions
├── 04_views/                # reporting views
├── 05_triggers/             # audit trigger
└── examples/                # seed staging + run the ETL
```

## How to run

With SQL*Plus or SQLcl against an Oracle 19c+ instance, from the repo root:

```sql
sqlplus your_user/your_password@your_db @install.sql
```

`install.sql` creates every object, seeds the staging table and runs the full
load, then prints the run log and the reporting views. To re-run just the ETL:

```sql
BEGIN pkg_sales_etl.run_full_load; END;
/
SELECT * FROM vw_sales_by_month;
```

## Notes on design choices

- **Full-refresh fact** keeps the demo simple; the dimension `MERGE` pattern and
  the `date_key` grain are ready for an **incremental** fact load.
- **`SAVE EXCEPTIONS`** means a single malformed staging row is logged and
  skipped rather than aborting the whole batch — important for real feeds.
- **Autonomous logging** separates observability from the business transaction.

---

<sub>Built by <a href="https://github.com/Vitor5236">João Vitor</a> · Personal / portfolio project demonstrating Oracle PL/SQL.</sub>
