# Week 3 · Dec 7-13 · AWS and data pipelines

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

## Chain-risk-copilot this week
Ingestion from AWS public blockchain datasets, streaming, CDC, orchestration, IAM.
