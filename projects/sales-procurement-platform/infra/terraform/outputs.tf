output "bucket_name" {
  description = "Landing bucket; use s3://<bucket_name>/cdc/ in STORAGE_ALLOWED_LOCATIONS"
  value       = aws_s3_bucket.landing.id
}

output "snowflake_role_arn" {
  description = "Use as STORAGE_AWS_ROLE_ARN in CREATE STORAGE INTEGRATION"
  value       = aws_iam_role.snowflake_s3.arn
}
