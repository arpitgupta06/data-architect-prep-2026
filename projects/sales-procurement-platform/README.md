# Sales & Procurement Platform — revision project

The hands-on project for the revision (switched from Chain-Risk-Copilot on Nov 25).
A domain you already know from DQF, so effort goes into architecture, not domain learning.

Domain: customers, sales orders + order lines, invoices, payments, vendors, purchase orders,
materials/parts. Starting data: Snowflake `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1` (free in every account),
plus a small Python simulator that writes order events into Postgres for the streaming weeks.

Target shape: Postgres (orders) + TPC-H -> Debezium/Kafka -> S3 -> Snowflake -> dbt
(bronze/silver/gold) -> quality checks -> BI + AI agent

| Week | Adds to the project | Status | Notes / decisions |
| --- | --- | --- | --- |
| 1 | Model: grain per fact, star vs Data Vault vs OBT, SCD2 on customer credit category | | |
| 2 | Load TPC-H into own database, dbt layers, snapshots, tests, RBAC (sales, procurement, finance) | | |
| 3 | Order simulator -> Debezium -> Kafka -> S3 -> Snowpipe; Airflow DAG; late-arriving invoices; least-privilege IAM | | |
| 4 | docker compose, Terraform, CI/CD | | |
| 5 | Agent/RAG over gold: questions on orders, suppliers, late invoices; evals; guardrails | | |
| 6 | Demo recording, final README, known limitations | | |

Follow `standards/project-structure.md` from day one.

## Architecture decisions (ADR-style)

Copy `templates/adr.md` into `decisions/` for each decision you'd defend in an interview.
