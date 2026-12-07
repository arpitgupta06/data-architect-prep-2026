# Week 3 · Dec 13-19 (moved from Dec 7-13) · AWS and data pipelines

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
