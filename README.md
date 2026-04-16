# Customer Transaction Intelligence Platform (CTIP)
### Pure Snowflake | No Stored Procedures | State-Driven Pipeline

---

## 🏦 Project Overview

A production-style banking data warehouse built entirely on Snowflake —  
designed around **state-driven execution**, not procedural step-by-step control.

Every layer reacts to the state of the layer before it.  
No Stored Procedures. No hardcoded logic. No manual interventions.

---

## 💡 Core Design Philosophy

> **Legacy ETL (Abinitio mindset):** You control every step. You tell the engine what to do next.  
> **Snowflake-native mindset:** You define states and reactions. The engine decides when to act.

| Snowflake Feature | State It Tracks |
|---|---|
| Stream | Has new data arrived since last consumed? |
| Task (WHEN clause) | Does the stream have rows worth processing? |
| COPY INTO | Has this file been loaded before? (idempotent) |
| Dynamic Table | Is source data fresher than my last refresh? |
| PIPELINE_AUDIT_LOG | What state is each pipeline step currently in? |

---

## 🏗️ Architecture

```
Operational Systems  →  CSV Files on Internal Stage (simulates S3)
                                    │
                              ┌─────▼──────┐
                              │  RAW Layer │  COPY INTO (PATTERN-based, idempotent)
                              └─────┬──────┘
                                    │ Streams detect new rows
                              ┌─────▼──────────┐
                              │ STAGING Layer  │  Cleanse, deduplicate, type-cast
                              └─────┬──────────┘
                                    │
                         ┌──────────▼──────────┐
                         │  WAREHOUSE Layer    │  SCD1 + SCD2 MERGE | FACT append
                         └──────────┬──────────┘
                                    │ Dynamic Tables react to FACT state
                         ┌──────────▼──────────┐
                         │     MART Layer      │  Auto-refreshed analytics
                         └─────────────────────┘
```

---

## 📁 Project Structure

```
CTIP/
├── 01_setup/
│   ├── 01_environment_setup.sql          # DB, schemas, warehouse, roles
│   └── 02_stage_and_fileformat.sql       # Internal stage + CSV format
│
├── 02_raw_layer/
│   ├── 01_raw_tables.sql                 # 5 RAW table definitions
│   └── 02_tasks_load_raw.sql             # 5 Tasks: COPY INTO + audit
│
├── 03_staging_layer/
│   ├── 01_staging_tables_and_streams.sql # 5 STG tables + 5 Streams
│   └── 02_tasks_load_staging.sql         # 5 Tasks: Stream → STG (parallel fan-out)
│
├── 04_warehouse_layer/
│   ├── 01_dimension_and_fact_tables.sql  # DIM (SCD1/SCD2) + FACT definitions
│   └── 02_tasks_load_warehouse.sql       # 4 DIM tasks + 1 FACT task
│
├── 05_mart_layer/
│   └── 01_dynamic_tables.sql             # 4 Dynamic Tables (auto-refresh)
│
├── 06_orchestration/
│   └── 01_activate_task_chain.sql        # Resume/suspend commands + task map
│
├── 07_monitoring/
│   ├── 01_control_and_audit_tables.sql   # FILE_LOAD_CONTROL + PIPELINE_AUDIT_LOG
│   └── 02_monitoring_queries.sql         # 8 health check queries
│
└── dataset/
    ├── customers.csv
    ├── accounts.csv
    ├── transactions.csv
    ├── branches.csv
    └── cards.csv
```

---

## ⚙️ Key Design Decisions

### No Stored Procedures
All transformation logic — COPY INTO, MERGE, INSERT — runs directly inside Task bodies.  
This keeps the pipeline readable, version-controllable, and free of procedural legacy patterns.

### SCD Type 2 — DIM_CUSTOMERS only
Customer attributes (city, country, name) can change.  
SCD2 preserves history so we can answer: *"Where did this customer live when this transaction occurred?"*  
`IS_CURRENT = TRUE` always points to the active record.

### SCD Type 1 — DIM_ACCOUNTS, DIM_BRANCHES, DIM_CARDS
These entities don't require historical tracking. Overwrite on change is the correct business decision.

### APPEND_ONLY Streams
Source files only insert — never update or delete at RAW layer.  
`APPEND_ONLY = TRUE` on streams improves performance and simplifies change detection.

### Parallel Fan-out at Staging
All 5 STG tasks trigger simultaneously after `TASK_RAW_CARDS`.  
They run in parallel — no artificial sequencing where none is needed.

### Dynamic Tables for Marts
No scheduled refresh tasks. Snowflake automatically refreshes marts when FACT data changes.  
`TARGET_LAG = '1 hour'` controls acceptable staleness.

### Lightweight Audit
Two INSERTs per Task: one at START, one at COMPLETED.  
No try/catch needed — Task failures captured natively in `INFORMATION_SCHEMA.TASK_HISTORY`.

---

## 🔄 Full Task Chain

```
TASK_RAW_CUSTOMERS  (Root — hourly CRON)
  └─► TASK_RAW_ACCOUNTS
        └─► TASK_RAW_TRANSACTIONS
              └─► TASK_RAW_BRANCHES
                    └─► TASK_RAW_CARDS
                          ├─► TASK_STG_CUSTOMERS    ─┐
                          ├─► TASK_STG_ACCOUNTS      │ parallel
                          ├─► TASK_STG_TRANSACTIONS  │ fan-out
                          ├─► TASK_STG_BRANCHES      │
                          └─► TASK_STG_CARDS        ─┘
                                                      │
                                              TASK_DIM_CUSTOMERS
                                                ├─► TASK_DIM_ACCOUNTS  ─┐
                                                ├─► TASK_DIM_BRANCHES   │ parallel
                                                └─► TASK_DIM_CARDS     ─┘
                                                                         │
                                                         TASK_FACT_TRANSACTIONS
                                                                         │
                                                         Dynamic Tables auto-refresh
```

---

## 🚀 Execution Order

Run scripts in this exact order:

```
01_setup/01_environment_setup.sql
01_setup/02_stage_and_fileformat.sql
07_monitoring/01_control_and_audit_tables.sql
02_raw_layer/01_raw_tables.sql
03_staging_layer/01_staging_tables_and_streams.sql
04_warehouse_layer/01_dimension_and_fact_tables.sql
02_raw_layer/02_tasks_load_raw.sql
03_staging_layer/02_tasks_load_staging.sql
04_warehouse_layer/02_tasks_load_warehouse.sql
05_mart_layer/01_dynamic_tables.sql
06_orchestration/01_activate_task_chain.sql
```

Then upload CSV files via SnowSQL and execute the root task:
```sql
EXECUTE TASK CONTROL.TASK_RAW_CUSTOMERS;
```

---

## 🛠️ Tech Stack

| Component | Technology |
|---|---|
| Platform | Snowflake |
| Ingestion | COPY INTO (Internal Stage, PATTERN-based) |
| Change Detection | Snowflake Streams (APPEND_ONLY) |
| Transformation | Direct SQL inside Task bodies |
| SCD Handling | UPDATE + INSERT (SCD2) / MERGE (SCD1) |
| Orchestration | Snowflake Tasks (chained + parallel fan-out) |
| Mart Layer | Dynamic Tables (auto-refresh) |
| Monitoring | PIPELINE_AUDIT_LOG + TASK_HISTORY |

---

## 👤 Author

**Avinash** — Data Engineer | Snowflake | dbt | Abinitio (12 years)  

*Version 2 of this project built with Snowflake + dbt — coming soon.*
