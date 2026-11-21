# Chain-risk-copilot — revision log

Code lives in its own repo (D:\Projects\data-engineering). This file records what each revision
week adds, so the project grows in step with the topics and becomes your strongest demo.

Target shape: source -> ingestion -> storage -> transformation -> quality -> AI apps/agents + BI

| Week | Adds to the project | Status | Notes / decisions |
| --- | --- | --- | --- |
| 0 | README, diagram, run steps, cleanup | | |
| 1 | Data model: grain, star vs Data Vault vs OBT, SCD2 | | |
| 2 | Snowflake load, dbt layers, tests, snapshots, RBAC | | |
| 3 | Kafka/CDC, Airflow DAG, S3 layout, least-privilege IAM | | |
| 4 | Docker compose, Terraform, CI/CD | | |
| 5 | Agent/RAG layer over the gold layer, evals, guardrails | | |
| 6 | Demo recording, final README, known limitations | | |

## Architecture decisions (ADR-style)

Copy `templates/adr.md` into `decisions/` for each decision you'd defend in an interview.
