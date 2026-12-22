# Week 4 · FOLDED INTO WEEK 3 (Dec 22 re-plan) · Python, Docker and Terraform

> Docker and Terraform are learned inside the Week 3 CDC pipeline (Dec 23-24). This folder stays for notes.

Full theory list: see the roadmap doc, Week 4.

## Hands-on checklist
- [ ] Async Python ingestion client: retries, Pydantic validation, pytest
- [ ] docker compose for Airflow, Kafka, Postgres, DataTalk API; multi-stage Dockerfile
- [ ] Terraform modules: S3, IAM roles, Snowflake warehouse/db/roles; remote state
- [ ] GitHub Actions: lint, test, dbt slim CI, terraform plan

## Stories to rehearse
- [ ] Laptop -> cloud: what broke making the pipeline reproducible
- [ ] Standardizing pipeline setup for juniors

## Architect question of the week
> Structure Terraform and CI/CD for dev, staging, prod across 3 teams without blocking each other.

Write your answer in `architect-question.md`.

## Sales & procurement platform this week
Containerize the stack, provision S3/IAM/Snowflake with Terraform, add CI/CD.

## Modeling decision (ADR)
- [ ] Schema for agent memory and vector metadata -> `projects/sales-procurement-platform/decisions/`

## GenAI thread (30 min/day)
- [ ] RAG: chunking, embeddings, hybrid search, reranking, vector store choice
