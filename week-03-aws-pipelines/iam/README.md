# Service-to-service IAM (least privilege)

Rule: one role per workload (EC2 instance profile, Lambda execution role, ECS task role, Glue job role).
Grant only the actions and resources the code uses. Never `*FullAccess` in production.

| Pair | Policy file | Done |
| --- | --- | --- |
| EC2 -> DynamoDB (one table) | ec2-dynamodb.json | [ ] |
| Lambda -> S3 + SQS | lambda-s3-sqs.json | [ ] |
| Glue -> S3 + Glue Catalog + KMS | glue-s3-catalog-kms.json | [ ] |
| ECS task -> Secrets Manager | ecs-secrets.json | [ ] |
| Snowflake storage integration -> S3 | snowflake-s3.json | [ ] |

For each: write the policy, the trust policy, and one line on why each action is needed.
Revise: conditions (LeadingKeys, SourceVpce, PrincipalTag), permission boundaries, SCPs,
resource policies, cross-account AssumeRole with external ID, Access Analyzer, policy simulator.
