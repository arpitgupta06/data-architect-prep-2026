# Week 3 · Dec 13-24 (extended Dec 22; includes Week 4 tools) · AWS and data pipelines

Full theory list: see the roadmap doc, Week 3.

## Hands-on checklist
- [ ] End-to-end pipeline: source -> Kafka/Airbyte -> S3 -> Snowflake -> dbt -> quality -> BI/agents
- [ ] CDC Postgres -> Kafka with Debezium; handle one schema change
- [ ] Idempotent Airflow DAG with backfill + alerting
- [ ] Least-privilege IAM roles for 5 service pairs (see iam/ folder)

## Stories to rehearse
- [ ] AWS Glue IAM permissions bug and fix
- [ ] Airflow DAG processing Airbyte metadata from S3
- [ ] Kafka schema evolution via JSON spillover columns (DataTalk)

## Architect question of the week
> Design a real-time pipeline for 50,000 events/sec with sub-minute freshness. What breaks first?

Write your answer in `architect-question.md`.

## Sales & procurement platform this week
Python order simulator -> Postgres -> Debezium -> Kafka -> S3 -> Snowpipe; Airflow DAG with backfill; late-arriving invoices; least-privilege IAM.

## Modeling decision (ADR)
- [ ] Event model for streaming and CDC: keys, ordering, late data -> `projects/sales-procurement-platform/decisions/`

## GenAI thread (30 min/day)
- [ ] LangGraph: StateGraph, reducers, conditional edges, checkpointers, interrupt

## Day-by-day (Dec 14-19)

| Day | Focus | Output |
| --- | --- | --- |
| Mon 14 | IAM least privilege (5 service pairs, incl. Snowflake storage integration -> S3) | `iam/*.json` |
| Tue 15 | CDC theory: query-based vs log-based, Postgres WAL + logical replication, Debezium event shape, snapshot mode, ordering, delivery guarantees. Docker compose: Postgres + Kafka + Kafka Connect (Debezium) | `notes/`, `hands-on/docker-compose.yml` |
| Wed 16 | Python order simulator (inserts, updates, deletes) -> Debezium -> Kafka; inspect events; add a column (schema change) | `hands-on/simulator.py` |
| Thu 17 | Kafka -> S3 -> Snowpipe -> RAW with `_loaded_at`; dbt staging: latest event per key, deletes, ingestion-time watermark (fixes late-arriving facts) | dbt models |
| Fri 18 | Airflow DAG: run dbt, backfill, alerting | `orchestration/` |
| Sat 19 | End-to-end mini build | demo |
| Sun 20 | Week 3 mock (+ Week 2 topics) | `mock-review.md` |

## Re-plan (Dec 22)

| Day | Focus |
| --- | --- |
| Tue 22 | Snowflake -> S3 storage integration (`iam/snowflake-s3-*.json`) |
| Wed 23 | docker compose: Postgres + Kafka + Debezium; order simulator; inspect events; add a column |
| Thu 24 | Kafka -> S3 -> Snowpipe -> RAW with `_loaded_at`; dbt latest-per-key, deletes, load-time watermark |

Dropped: IAM Glue + ECS exercises (Notion questions instead), Airflow build (design discussion).
