# Snowpipe loading from S3 `cdc/` (ap-south-1, account 111122223333)

Role name: `snowflake-revision-s3-role`. Integration name used below: `s3_revision_cdc` (change it if yours differs).

| File | Type | Attached to | What it answers |
|---|---|---|---|
| `snowflake-s3-trust.json` | Resource-based (the role's trust policy) | The role | Who can assume the role: the Snowflake IAM user, and only with the right external ID |
| `snowflake-s3-permissions.json` | Identity-based | The role | What the role can do: read `cdc/*`, list `cdc/`, find the bucket region |

## Actions and resources
- `s3:GetObject` applies to **objects**: `arn:aws:s3:::revision-raw-landing/cdc/*`.
- `s3:ListBucket` applies to the **bucket**: `arn:aws:s3:::revision-raw-landing`, limited with the condition `s3:prefix` like `cdc/*`.
- `s3:GetBucketLocation` applies to the **bucket**.
- `s3:GetObjectVersion` (objects) is in Snowflake's own example. Add it only if the bucket has versioning turned on.
- If the bucket is encrypted with your own KMS key, the role also needs `kms:Decrypt` on it.

## Setup order (the trust policy is written twice)
1. Create the role with a temporary trust policy: your own AWS account ID as the principal and a placeholder
   external ID such as `0000` (Snowflake's setup guide does this). Attach the permissions policy.

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Effect": "Allow",
         "Principal": { "AWS": "arn:aws:iam::111122223333:root" },
         "Action": "sts:AssumeRole",
         "Condition": { "StringEquals": { "sts:ExternalId": "0000" } }
       }
     ]
   }
   ```

2. In Snowflake (ACCOUNTADMIN, or a role with the CREATE INTEGRATION privilege), create the integration. The
   `STORAGE_ALLOWED_LOCATIONS` line is a second lock: even if the IAM policy were broader, the integration
   could not reach other folders.

   ```sql
   CREATE STORAGE INTEGRATION s3_revision_cdc
     TYPE = EXTERNAL_STAGE
     STORAGE_PROVIDER = 'S3'
     ENABLED = TRUE
     STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::111122223333:role/snowflake-revision-s3-role'
     STORAGE_ALLOWED_LOCATIONS = ('s3://revision-raw-landing/cdc/');
   ```

3. Run `DESC INTEGRATION s3_revision_cdc;` and copy `STORAGE_AWS_IAM_USER_ARN` and `STORAGE_AWS_EXTERNAL_ID`.
4. Replace both placeholders in `snowflake-s3-trust.json` and update the role's trust policy. This replaces the
   account ID and the `0000` from step 1.
5. Grant `USAGE` on the integration only to the role that creates the stage and the pipe:
   `GRANT USAGE ON INTEGRATION s3_revision_cdc TO ROLE <stage_and_pipe_role>;`

## Why the external ID matters (corrected)
- Snowflake creates a **single IAM user per Snowflake account**, and every S3 storage integration in that Snowflake
  account references it. It is not shared across Snowflake customers.
- The external ID is **unique to each integration**. Without it, any integration in your Snowflake account (for
  example one made by another team that points at your role ARN) could use your role.
- It is still the confused-deputy problem, with a narrower "who": Snowflake is the deputy, and the external ID proves
  which integration the request is for.
- Same idea as `--source-account` in the Lambda exercise: both prove who the service is acting for. Snowflake is
  outside AWS, so `aws:SourceAccount` can't do that job and the external ID does.

## Interview points
- Two locks: IAM (the role can only read `cdc/`) and Snowflake (`STORAGE_ALLOWED_LOCATIONS` only allows `cdc/`).
- The trust policy is written twice because the Snowflake user ARN and external ID exist only after the integration is created.
- Limit who can use the integration: grant `USAGE` only to the role that creates the stage and pipe.
