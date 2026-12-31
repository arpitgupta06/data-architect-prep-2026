# week-04-python-docker-terraform session log

Summary of this week's sessions with Claude: questions asked, your answers, suggestions and decisions.

## Dec 24 (Thu): Terraform for the landing bucket + Snowflake role (about 9/10)

- `projects/sales-procurement-platform/infra/terraform/`: S3 bucket (public access blocked, cdc/ expires after
  30 days) and snowflake-revision-s3-role with the Dec 22 policies. validate passes; applied on a local emulator.
- Two-pass apply: placeholders (own account root + 0000), then the real values from DESC INTEGRATION.
- Fix before apply: Kafka-retention comment in s3.tf; real account ID in terraform.tfvars.
- Open: 4 questions (state, locking, drift, version pinning). Next: apply on AWS, storage integration.
- Notes: `infra/terraform/terraform_review.md`.

## Dec 30 (Wed): tombstones, Snowpipe gaps, reconcile

- Tombstone = null-value message after a delete; dropped in the sink; leaves an offset gap after each `d`.
- Gaps between S3 and Snowflake: unannounced files (REFRESH, 7 days), failed files skipped silently (SKIP_FILE),
  duplicates from manual COPY (separate load history). Dedupe on topic + kafka_offset makes reloads safe.
- Added `snowpipe/04_reconcile.sql` (S3 list vs COPY_HISTORY: missing, failed, short loads, double loads).
  Not yet run against the account. Notes: `notes/tombstones-and-snowpipe-gaps.md`.
