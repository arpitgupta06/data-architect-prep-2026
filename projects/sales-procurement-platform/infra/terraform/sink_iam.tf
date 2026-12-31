# Write-only identity for the Kafka -> S3 sink. The Snowflake role only reads; this user only writes.
# It is a user with an access key because Kafka Connect runs on a laptop. On EC2, ECS or MSK Connect,
# use a role instead: no long-lived key to leak or rotate.
data "aws_iam_policy_document" "kafka_sink_write" {
  statement {
    sid       = "WriteCdcObjectsOnly"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:AbortMultipartUpload"]
    resources = ["${aws_s3_bucket.landing.arn}/cdc/*"]
  }
}

resource "aws_iam_user" "kafka_sink" {
  name = "kafka-s3-sink"
}

resource "aws_iam_user_policy" "kafka_sink_write" {
  name   = "kafka-s3-sink-write-cdc"
  user   = aws_iam_user.kafka_sink.name
  policy = data.aws_iam_policy_document.kafka_sink_write.json
}

# No aws_iam_access_key resource on purpose: it would store the secret key in the state file in plain text.
# Create the key by hand:  aws iam create-access-key --user-name kafka-s3-sink
