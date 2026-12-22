# Review of snowflake-s3-permissions.json + snowflake-s3-trust.json (Dec 22): about 9.5/10

## Strong
- Read-only: GetObject on `cdc/*` objects; ListBucket on the BUCKET with an `s3:prefix` condition
  limited to `cdc/*`; GetBucketLocation on the bucket. Object vs bucket resources correct.
- Trust: principal = the integration's IAM user ARN; `sts:ExternalId` condition. Exactly right.
- External ID reasoning: confused deputy, Snowflake as the deputy; aws:SourceAccount can't help because
  Snowflake isn't an AWS service principal, so the external ID does that job.

## Correction (external ID)
- Snowflake docs: it creates a SINGLE IAM user for your Snowflake account, referenced by all S3 storage
  integrations in that account. So the user isn't shared across Snowflake customers; it's shared across
  all integrations in YOUR account. The external ID is per integration: without it, any integration in
  your account (another team's, or one created by any role with CREATE INTEGRATION) that names your role
  ARN could assume it. The confused-deputy framing still holds.

## Additions
1. Snowflake's documented policy also has s3:GetObjectVersion: needed only if bucket versioning is on.
2. Step 1 uses a temporary trust policy: your own AWS account ID + external ID placeholder `0000`, replaced in step 4.
3. Second layer on the Snowflake side: STORAGE_ALLOWED_LOCATIONS = ('s3://revision-raw-landing/cdc/').
   Even if the IAM policy were broader, the integration can't reach other paths. Defence in depth.
4. Who can use the integration: CREATE STORAGE INTEGRATION needs ACCOUNTADMIN (or the granted privilege);
   then GRANT USAGE ON INTEGRATION only to the loader role that creates the stage/pipe.
5. SSE-KMS with a customer-managed key -> kms:Decrypt on that key.

## Bonus (not answered)
Auto-ingest is NOT IAM: it's an S3 bucket event notification (ObjectCreated on prefix cdc/) whose
destination is the SQS queue ARN Snowflake shows in SHOW PIPES (notification_channel). Snowflake owns that
queue and its policy. If the bucket already has a notification on the same prefix, use SNS fan-out or
EventBridge instead (S3 allows only one destination per overlapping prefix/event).
