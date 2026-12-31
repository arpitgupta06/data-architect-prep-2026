variable "bucket_name" {
  description = "Globally unique S3 bucket name: revision-raw-landing plus your own suffix, e.g. revision-raw-landing-ag-2026."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "Use 3-63 lowercase letters, digits, dots or hyphens."
  }
}

variable "snowflake_iam_user_arn" {
  description = "STORAGE_AWS_IAM_USER_ARN from DESC INTEGRATION s3_revision_cdc. Before the integration exists, use your own account root ARN as a placeholder."
  type        = string
}

variable "snowflake_external_id" {
  description = "STORAGE_AWS_EXTERNAL_ID from DESC INTEGRATION s3_revision_cdc. Before the integration exists, use a placeholder such as 0000."
  type        = string
  sensitive   = true
}

variable "snowpipe_queue_arn" {
  description = "notification_channel from SHOW PIPES. Leave empty until the pipes exist."
  type        = string
  default     = ""
}
