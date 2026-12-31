resource "aws_s3_bucket" "landing" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "landing" {
  bucket = aws_s3_bucket.landing.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Kafka only keeps messages for 7 days by default, so it is not a long-term copy. After that,
# cdc/ is the only replay source if Snowflake RAW is lost (for example when a trial ends).
# 30 days is enough for this project; lengthen it if you need a longer replay window.
resource "aws_s3_bucket_lifecycle_configuration" "landing" {
  bucket = aws_s3_bucket.landing.id

  rule {
    id     = "expire-cdc-after-30-days"
    status = "Enabled"

    filter {
      prefix = "cdc/"
    }

    expiration {
      days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
