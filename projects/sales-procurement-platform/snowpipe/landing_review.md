# Review of the CDC landing answers (Dec 30): about 9/10

## Answers
1. Separate identity for the sink: correct. A leaked laptop key can only add or overwrite files under `cdc/`;
   it can't read them. The Snowflake role can only read, and only Snowflake can assume it.
2. No `aws_iam_access_key` in Terraform: correct. State would hold the secret in plain text. The best fix is no
   long-lived key at all: on EC2, ECS or MSK Connect the sink would use a role.
3. VARIANT: right choice, but the reason needs one fix. Typed columns would not always fail on a new column:
   - new column, pipe reads named fields (`$1:after:status::string`): the load succeeds and the new field is
     SILENTLY dropped. That's worse than a failure, because nobody notices.
   - type changes so a cast fails: the file fails to load.
   - column renamed or removed: the field loads as NULL.
   VARIANT keeps everything, so you can add `channel` in dbt later and still have its history.
   The cost: problems move downstream, so dbt needs type casts and tests (not_null, accepted_values).
4. Check 4 and load order: right conclusion, right conditions (everything arrived, no gaps).
   CORRECTION, second time: `lsn` does NOT come from commit order. It is the position where the change was
   WRITTEN. Commit order is the order Debezium emits, i.e. the Kafka offset. Check 4 is still right because it
   compares events of ONE row, and a row lock means the second change can't be written until the first commits.

## Say it in one line
"Per key, the highest LSN is the latest change, because row locks serialise writes to a row. Across keys, LSN
order and commit order can differ, so I never use LSN as a global ordering."

## Before committing
- `01_storage_integration.sql` now contains the real AWS account ID: put `<AWS_ACCOUNT_ID>` back.
  `week-03-aws-pipelines/hands-on/external-integration.sql` has it too, and duplicates this file: delete it.
- `provider.tf` is git-ignored, so a fresh clone or GitHub Actions has no region or tags. Better: commit it
  without the `profile` line, and choose the profile in the shell: `$env:AWS_PROFILE = "terraform-learner"`.

## Still open
- `snowpipe_queue_arn` isn't in terraform.tfvars yet, so S3 doesn't tell Snowpipe about new files.
- Results of `03_checks.sql`, checks 4 and 5.
