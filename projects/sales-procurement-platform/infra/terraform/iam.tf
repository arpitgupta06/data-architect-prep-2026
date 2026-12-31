# Trust policy: who can assume the role (the Snowflake IAM user, only with this integration's external ID).
data "aws_iam_policy_document" "snowflake_trust" {
  statement {
    sid     = "AllowSnowflakeToAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [var.snowflake_iam_user_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.snowflake_external_id]
    }
  }
}

# Permissions policy: read-only, limited to the cdc/ prefix.
data "aws_iam_policy_document" "snowflake_s3_read" {
  statement {
    sid       = "ReadCdcObjectsOnly"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.landing.arn}/cdc/*"]
  }

  statement {
    sid       = "ListCdcFolderOnly"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.landing.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["cdc/*"]
    }
  }

  statement {
    sid       = "FindBucketRegion"
    effect    = "Allow"
    actions   = ["s3:GetBucketLocation"]
    resources = [aws_s3_bucket.landing.arn]
  }
}

resource "aws_iam_role" "snowflake_s3" {
  name               = "snowflake-revision-s3-role"
  description        = "Assumed by the Snowflake storage integration to read cdc/ files for Snowpipe"
  assume_role_policy = data.aws_iam_policy_document.snowflake_trust.json
}

resource "aws_iam_role_policy" "snowflake_s3_read" {
  name   = "snowflake-s3-read-cdc"
  role   = aws_iam_role.snowflake_s3.id
  policy = data.aws_iam_policy_document.snowflake_s3_read.json
}
