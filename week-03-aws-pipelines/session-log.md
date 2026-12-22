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
