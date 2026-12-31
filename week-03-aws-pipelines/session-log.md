# week-03-aws-pipelines session log

Summary of this week's sessions with Claude: questions asked, your answers, suggestions and decisions.

## Dec 14 (Mon): where are Debezium and CDC?

- They are Week 3 (Tue 15 - Thu 17), after IAM: S3 + Snowpipe need IAM roles first.
- Day-by-day plan added to this week's README.
- Starter question: why not just poll `WHERE updated_at > last_run` instead of Debezium?

## Dec 14 (Mon): polling vs CDC answer

Your answer (very strong): hard deletes invisible; intermediate states lost; updated_at untrustworthy
(bulk/manual updates, clock skew, missing triggers); long transactions commit after their timestamp
(rows skipped forever); boundary/tie bugs (> vs >=, precision, last_run = job start); no DDL, scan load,
latency floor. When polling is fine + mitigations (overlap window, idempotent upsert, reconciliation).
Added: CDC's own costs (for "what are the downsides of CDC?"):
- Postgres replication slot retains WAL while the consumer is down -> disk fills on the PRIMARY.
- Initial snapshot of big tables; at-least-once delivery -> duplicates, consumers must be idempotent.
- Default REPLICA IDENTITY gives only the key in `before`; FULL for whole before-images (more WAL).
- Postgres connector doesn't emit DDL events; schema changes show up when rows with the new shape arrive.
- Kafka log compaction keeps only the latest event per key: history must be stored before compaction.
- More moving parts to run, monitor and secure (Kafka, Connect, slots, schema registry).
Practice: say the 6 points out loud in 60 seconds without notes.

## Dec 15 (Tue): Notion connected

- Private Notion page "Data + AI Architect Prep 2026" (https://app.notion.com/p/437cd7e80b6a8174bff7d8ce6ad86b85)
  with two databases: Job Applications (Accenture row added) and Interview Question Bank
  (20 questions from Weeks 1-3, Red/Amber/Green confidence + next review date).
- Split: repo = proof (code, SQL, ADRs, logs); Notion = cockpit (applications, question review).

## Dec 15 (Tue): IAM exercise 1, EC2 -> DynamoDB (9/10)

Strong: trust vs permission separated, 4 scoped actions, Query on indexes only, IMDSv2 answer.
Check: aws:SourceAccount on an EC2 trust policy may block credentials; real control is iam:PassRole
(+ iam:PassedToService). KMS key permissions if CMK; split into two files for the CLI.
Notes: `iam/ec2-dynamodb_review.md`. Next: Lambda -> S3 + SQS.

## Dec 20 (Sun): IAM exercise 1 re-review, 9.5/10

Split into trust / permissions / passrole / kms + notes table. Notes appended to `iam/ec2-dynamodb_review.md`.
Calendar: Week 3 planned end Dec 19; done so far = IAM exercise 1 + polling vs CDC theory. Re-plan proposed.

## Dec 22 (Tue): IAM exercise 2, Lambda -> S3 + SQS (about 9/10)

Trust + prefix-scoped GetObject + one-queue SendMessage + own log group: correct. Missing (c): S3 needs a
resource-based policy on the function (lambda add-permission, principal s3.amazonaws.com, source-arn +
source-account). Notes: `iam/lambda-s3-sqs_review.md`.

## Dec 22 (Tue): re-plan applied + Snowflake trial ending

- Re-plan applied to roadmap doc, diagram and folder: Week 3 extended to Dec 24 with Week 4 folded in;
  Week 5 GenAI Dec 25-29; Week 6 Dec 30-31.
- Snowflake trial ends in ~3 days. Advice: everything is rebuildable from code; start a fresh trial
  (Enterprise edition, needed for masking) and rebuild with one script, or upgrade to on-demand with a
  resource monitor capping spend. Before expiry: export snap_customer if you want its history.

## Dec 22 (Tue): rebuild runbook + Snowflake -> S3 exercise set

- `projects/sales-procurement-platform/rebuild.md`: new-account runbook (Enterprise, AWS Mumbai,
  run order setup -> rbac 0-c -> profiles.yml -> dbt build -> rbac d -> SCD2 history; no ownership
  transfer needed in a fresh account; verification checklist).
- Exercise 3: Snowflake storage integration -> S3 (`iam/snowflake-s3-*.json`), read-only on
  `revision-raw-landing/cdc/`, trust via integration IAM user ARN + external ID (finalised Dec 24).

## Dec 22 (Tue): IAM exercise 3, Snowflake -> S3 (about 9.5/10)

Permissions read-only and prefix-scoped; trust with IAM user ARN + external ID. Correction: Snowflake
uses one IAM user per Snowflake account (shared by all its integrations), so the external ID separates
integrations. Adds: GetObjectVersion, temporary trust (0000), STORAGE_ALLOWED_LOCATIONS, USAGE on the
integration, KMS. Bonus answer: auto-ingest = bucket event notification to Snowflake's SQS, not IAM.
Notes: `iam/snowflake-s3_review.md`. IAM part of Week 3 complete.

## Dec 22 (Tue): CDC docker compose (branch feature/cdc-debezium)

- Created `projects/sales-procurement-platform/cdc/`: docker-compose.yml (Postgres 16 with wal_level=logical,
  Kafka 3.9 KRaft single node, Debezium Connect 3.0, Kafka UI), .env.example, postgres/init/01_schema.sh
  (sales schema, REPLICA IDENTITY FULL, publication dbz_publication, least-privilege debezium user, seed rows),
  README. Root .gitattributes: *.sh eol=lf (CRLF breaks the init script on Windows).
- Questions set: logical WAL, two listeners, healthchecks/depends_on, debezium user vs superuser, future tables.
- Next: connectors/postgres-sales.json, register via REST, read change events.

## Dec 22 (Tue): why Postgres, why WAL

- Postgres = the operational source system (the orders app's OLTP database), like SAP in DQF.
  CDC needs a live database where rows change; TPC-H in Snowflake is static and already analytical.
- WAL = write-ahead log: every committed change is written to it first (durability, crash recovery,
  replication). CDC reads it to get every insert/update/delete in commit order without scanning tables.
  wal_level=logical decodes row-level changes; replication slot = bookmark; publication = which tables.

## Dec 22 (Tue, evening): compose answers + stack healthy

- Answers 1-5 all correct. Adds: with one listener, laptop clients get "kafka:9092" back from the bootstrap
  and can't resolve it; depends_on only helps at startup (later restarts need retries); Snowflake's
  equivalent of ALTER DEFAULT PRIVILEGES is FUTURE grants; Postgres 15+ `FOR TABLES IN SCHEMA sales`
  makes the publication include new tables automatically.
- docker compose ps: postgres, kafka, connect healthy; kafka-ui up.
- Added connectors/postgres-sales.json (pgoutput, env config provider for the password, slot debezium_sales,
  snapshot initial, decimals as strings, tombstones, heartbeat) + README section with register commands.

## Dec 23 (Wed): change events, schema change, order simulator

- Event anatomy: `op` r (snapshot read) / c / u / d; `before`/`after` (full before-image thanks to REPLICA
  IDENTITY FULL); delete is followed by a tombstone (null value, same key, for log compaction);
  order by `source.lsn`, not `updated_at` (app-set, forgettable, no value on deletes).
- Schema change: `ALTER TABLE sales.orders ADD COLUMN channel` produced no event; the connector picked it up
  from the next row (old rows' `before` shows `channel: null`). DDL isn't captured; publication has no
  column list, so new columns flow, new tables don't.
- Built `cdc/simulator/order_simulator.py` (psycopg2): weighted new order / status change / balance change /
  line delete / new customer, one transaction each, `--rate --count --seed`.
  Fixes after review: `--seed` also needs `setseed()` for Postgres `random()`; deletes only from `placed`
  orders with more than one line. README has a simulator section.
- Gotchas: Git Bash rewrites `/opt/...` paths in `docker exec` (set `MSYS_NO_PATHCONV=1`); PowerShell needs
  backtick continuation.
- Next: Kafka -> S3 (sink), Snowpipe, dbt staging for `channel`.

## Dec 23 (Wed, evening): review notes (simulator about 8.5/10)

- Why CDC when TPC-H is static: two separate sources. TPC-H = modeling at volume (already in Snowflake);
  Postgres = the live orders app that CDC captures. Events land in their own RAW tables, kept apart from TPC-H.
- Correction on LSN: it is assigned when the change is written to the WAL, not at commit. Debezium emits in
  commit order, so LSNs can go backwards between different rows; latest-per-key by lsn is still safe.
- ADD COLUMN with a DEFAULT sends no events for existing rows: the warehouse needs a backfill or new snapshot.
- An order and its lines go to different topics, so a line can land before its order. Handle it in dbt.
- Notes: `projects/sales-procurement-platform/cdc/simulator/order_simulator_review.md`. 5 questions in Notion.

## Dec 30 (Wed): Kafka -> S3 -> Snowpipe landing (answers about 9/10)

- New Snowflake trial in us-east-1; Terraform applied with its ARN and external ID, plus a write-only IAM user for the sink.
- Aiven S3 sink added through a multi-stage Dockerfile; Kafka data now in a volume (offset reset + reused file
  names = Snowpipe skips files for 14 days). `snowpipe/02` = RAW_CDC tables and pipes, `03` = checks.
- Corrections: LSN is write position, not commit order (second time). Typed pipes drop a new column silently
  rather than failing.
- Next: set snowpipe_queue_arn and apply, run the checks, then dbt on RAW_CDC.
- Notes: `projects/sales-procurement-platform/snowpipe/landing_review.md`.

## Dec 31 (Thu): dbt on the change events (models 9.5/10, answers 9/10)

- `dbt_snowflake`: stg_cdc_* views (one row per event) and cdc_*_current incremental tables (latest state per key,
  deletes kept as is_deleted, watermark on loaded_at). This closes "late-arriving facts" from Week 2.
- Offset check on order_lines: 0 gaps. Postgres row counts still to compare with 14 / 73 / 174.
- Fixed in all three matches_events tests: bounded by the table's max(loaded_at), since staging is a live view.
- Correction: loaded_at is the load START, so a slow file can appear behind the watermark. That's why there is a lookback.
- Customers and order_lines models: tested on an emulator, not yet built in Snowflake.
- Next: build twice, prove the mask, relationships tests, commit and PRs.
- Notes: `projects/sales-procurement-platform/dbt_snowflake/models/marts/cdc_models_review.md`.
