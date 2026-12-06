variable "bucket_name" {
  description = "Name of the S3 bucket that holds Terraform state."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be a valid S3 bucket name (3-63 chars, lowercase, digits, dots, hyphens)."
  }
}

variable "kms_key_arn" {
  description = "KMS key for state encryption. When null, the module creates a dedicated key."
  type        = string
  default     = null
}

variable "noncurrent_version_expiration_days" {
  description = "Days to keep old state versions before they expire."
  type        = number
  default     = 90

  validation {
    condition     = var.noncurrent_version_expiration_days >= 1
    error_message = "noncurrent_version_expiration_days must be at least 1."
  }
}

variable "force_destroy" {
  description = "Allow destroying the bucket with state inside. Only for throwaway environments."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags for the resources, on top of the provider's default_tags."
  type        = map(string)
  default     = {}
}
