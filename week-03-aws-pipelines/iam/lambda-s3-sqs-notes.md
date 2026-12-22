# Lambda: S3 -> Lambda -> SQS (ap-south-1, account 111122223333)

Function name used in the files: `orders-file-to-sqs` (change it if yours differs).

| File | Type | Attached to | What it answers |
|---|---|---|---|
| `lambda-s3-sqs-trust.json` | Resource-based (the role's trust policy) | The execution role | Who can assume the role: `lambda.amazonaws.com` |
| `lambda-s3-sqs-permissions.json` | Identity-based | The execution role | What the function can do: read `orders/*`, send to `orders-queue`, write its own logs |
| function resource policy (command below) | Resource-based | The Lambda function | Who can invoke the function: S3 |

## How S3 gets permission to invoke the Lambda
It is not in the role. The role controls what the function can do. Permission to call the function goes on the
function itself, as a resource-based policy:

```bash
aws lambda add-permission --function-name orders-file-to-sqs --statement-id s3-invoke \
  --action lambda:InvokeFunction --principal s3.amazonaws.com \
  --source-arn arn:aws:s3:::revision-raw-landing --source-account 111122223333
```

The bucket's event notification for the `orders/` prefix is a separate setting on the bucket.

## Why `--source-account` matters (confused deputy)
- S3 bucket names are global. If your bucket `revision-raw-landing` is deleted, someone in another AWS account can
  create a bucket with the same name.
- A bucket ARN has no account ID in it, so `--source-arn` alone cannot tell the two buckets apart.
- Without the account check, the other account's bucket could trigger your function. S3 is the deputy, acting on
  behalf of a caller you never meant to trust.
- `--source-account` pins the bucket to your account. Queue and function ARNs contain the account ID, so they do not have this gap.

## Compare with the EC2 exercise
- EC2 trust policy: no condition. A role can only reach an instance through the instance profile, and
  `iam:PassRole` controls who can attach the role. There is no confused-deputy gap to close, and an
  `aws:SourceAccount` condition might stop EC2 getting credentials.
- Lambda resource policy: the condition does real work, because a service is acting on a resource that anyone can name.

## Interview points
- Two separate questions: what can the function do (the role) and who can call the function (its resource policy).
- No `s3:ListBucket` in the role: the function reads only keys it is given by the S3 event, only under `orders/*`.
- Logs are scoped to the function's own log group, `/aws/lambda/<function-name>`.
- **Better than `logs:CreateLogGroup`:** create the log group in Terraform with a retention period and give the role
  only `CreateLogStream` and `PutLogEvents`. Lambda's auto-created log groups keep logs forever, which costs money.
  (The permissions file no longer has `logs:CreateLogGroup`, so the log group must exist before the function first runs.)
- **Batching:** `sqs:SendMessage` also covers `SendMessageBatch`, so batching messages per file needs no extra permission.
- **Debugging:** without `s3:ListBucket`, a missing object returns 403 Access Denied instead of 404. This can be
  confusing when debugging.
- **Delivery:** S3 events are delivered at least once, and S3 to Lambda is asynchronous. Add an on-failure
  destination or DLQ (needs `sqs:SendMessage` on the DLQ) and make downstream consumers idempotent. Same lesson as CDC.
- If the bucket or queue uses a customer-managed KMS key, the role also needs KMS permissions: `kms:Decrypt` for the
  S3 read, and `kms:GenerateDataKey` plus `kms:Decrypt` for the SQS send.
