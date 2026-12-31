# Review of infra/terraform (Dec 24): about 9/10

Checked with Terraform 1.17.3 and AWS provider 6.75.0 (the version in the lock file): `fmt` clean,
`validate` passes. Applied against a local AWS emulator, not real AWS: 5 resources created. Swapping the
placeholders for new values updated the role in place, without replacing the role or the bucket.

## Strong
- Both Dec 22 policies carried over exactly as `aws_iam_policy_document`: GetObject on objects, ListBucket
  and GetBucketLocation on the bucket, trust limited by external ID.
- Bucket ARN comes from the resource, so the name lives in one variable.
- All four public access blocks; lifecycle scoped to `cdc/`; unfinished multipart uploads cleaned up too.
- Placeholders solved the right way: own account root + 0000 now, real values on a second apply.
- Lock file not ignored; state and terraform.tfvars ignored; tfvars.example explains both passes.

## Fix before apply
1. The comment in s3.tf is wrong: Kafka is not a long-term copy (default retention is 7 days). After that,
   `cdc/` is the only place to replay from if Snowflake RAW is lost, and RAW goes when the trial ends.
   Fix the comment, and choose the days on purpose: 30 is fine here, longer in production.
2. In terraform.tfvars, use your REAL 12-digit account ID. AWS rejects a trust policy whose principal
   doesn't exist, so the example 111122223333 can fail. Safer: `data "aws_caller_identity" "current" {}`
   and build the root ARN from its account_id.

## Worth knowing
1. `sensitive = true` on the external ID hides little: the plan still printed the old and new ID inside the
   trust policy, and state stores it in plain text. AWS says an external ID isn't a secret, so this is
   fine here. For a real password, keep it out of Terraform state altogether.
2. `>= 1.10` also allows a future Terraform 2.0. Use `~> 1.10` to stay on 1.x.
3. The bucket name rule allows dots. Prefer hyphens only: dots break HTTPS on bucket-style URLs.
4. `terraform destroy` fails while the bucket holds files (BucketNotEmpty). That's a useful safety net;
   empty the bucket first, or set `force_destroy = true` in a throwaway environment only.

## Still missing for the pipeline (add as we get there)
- An identity that can WRITE to `cdc/` (s3:PutObject only) for the Kafka -> S3 sink. The current role only reads.
- The bucket notification (`aws_s3_bucket_notification`) to Snowflake's SQS queue, after the pipe exists.

## Still to answer
1. What is in the state file, and why must it stay out of git?
2. What goes wrong when a second person runs apply with local state, and how does an S3 backend fix it?
3. Someone changes the bucket in the console. What does the next plan show?
4. What does `~> 6.0` allow, and what does the lock file add?

## Second review (Dec 24, after the first apply on AWS)
- First apply worked: bucket, public access block, lifecycle, role and policy are in the state.
- Fixed: the replay comment in s3.tf, and the real account ID in the trust placeholder.
- NOT done yet: terraform.tfvars holds the real Snowflake ARN and external ID, but it was edited after the last
  apply. The state still trusts account root + 0000, so Snowflake can't assume the role. Apply again:
  expect 0 to add, 1 to change (the role), 0 to destroy.
- Region changed from ap-south-1 to us-east-1. Fine only if the Snowflake account is in us-east-1 too:
  `select current_region();`. Update rebuild.md, which may still say Mumbai.
- The CREATE STORAGE INTEGRATION SQL isn't in the repo yet. Save it, so the rebuild stays code only.
