# Review of lambda-s3-sqs-trust.json + lambda-s3-sqs-permissions.json (Dec 22): about 9/10

## Strong
- Trust: only lambda.amazonaws.com can assume the execution role.
- s3:GetObject on `revision-raw-landing/orders/*` only (prefix-scoped, no ListBucket, no write).
- sqs:SendMessage on one queue ARN.
- Logs scoped to this function's own log group, not `arn:aws:logs:*` like the AWS managed policy.

## Missing
- (c) not answered: S3 invoking the Lambda is a RESOURCE-BASED policy on the function, not the role:
    aws lambda add-permission --function-name orders-file-to-sqs --statement-id s3-invoke \
      --action lambda:InvokeFunction --principal s3.amazonaws.com \
      --source-arn arn:aws:s3:::revision-raw-landing --source-account 111122223333
  Here --source-account matters (contrast with EC2): bucket names are global, so without it a bucket
  with that name in another account could invoke your function (confused deputy).

## Worth knowing
1. Better than logs:CreateLogGroup: create the log group in Terraform with a retention period and give the
   role only CreateLogStream + PutLogEvents. Lambda's auto-created groups keep logs forever (cost).
2. sqs:SendMessage also covers SendMessageBatch: no extra permission to batch messages per file.
3. Without s3:ListBucket, a missing object returns 403 Access Denied instead of 404: confusing when debugging.
4. Encryption: SSE-KMS bucket with a customer-managed key -> kms:Decrypt; SQS with a customer-managed key
   -> kms:GenerateDataKey + kms:Decrypt on the queue's key.
5. S3 events are delivered at least once and S3 -> Lambda is async: add an on-failure destination / DLQ
   (needs sqs:SendMessage on the DLQ) and make downstream consumers idempotent. Same lesson as CDC.
