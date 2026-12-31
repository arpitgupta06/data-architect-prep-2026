# Tells Snowpipe about new files: S3 -> the SQS queue that Snowflake owns.
# The queue ARN exists only after the first pipe is created (SHOW PIPES, notification_channel column),
# so this is skipped (count = 0) until snowpipe_queue_arn is set in terraform.tfvars.
# One rule covers all three pipes: Snowflake uses one queue per region for the account.
resource "aws_s3_bucket_notification" "snowpipe" {
  count  = var.snowpipe_queue_arn == "" ? 0 : 1
  bucket = aws_s3_bucket.landing.id

  queue {
    id            = "snowpipe-cdc"
    queue_arn     = var.snowpipe_queue_arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "cdc/"
  }
}
