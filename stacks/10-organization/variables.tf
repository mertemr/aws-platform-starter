variable "aws_endpoint" {
  description = "Emulator endpoint (Floci) or null for real AWS. No default on purpose: every run states its target."
  type        = string
  nullable    = true

  validation {
    condition     = var.aws_endpoint == null || can(regex("^http://(localhost|127\\.0\\.0\\.1|aps-floci)(:[0-9]+)?$", var.aws_endpoint))
    error_message = "aws_endpoint must be null (real AWS) or a local emulator URL."
  }
}

variable "region" {
  description = "Home region."
  type        = string
  default     = "us-east-1"
}

variable "account_id" {
  description = "Account this stack runs in. The provider refuses credentials for any other account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be 12 digits."
  }
}

variable "name_prefix" {
  description = "Prefix for globally unique names."
  type        = string
  default     = "aps"
}

variable "tags" {
  description = "Cost allocation and ownership tags applied to every resource through default_tags."
  type        = map(string)
}

variable "account_email_domain" {
  description = "Mail domain for member account root emails (plus-addressed: aws+<account>@domain)."
  type        = string
}

variable "close_accounts_on_deletion" {
  description = "Close member accounts when removed from code. Only for throwaway environments."
  type        = bool
  default     = false
}

variable "allowed_regions" {
  description = "Regions member accounts may use."
  type        = list(string)
}

variable "scp_exempt_principal_arns" {
  description = "Principals not bound by the region allow-list and audit protection SCPs."
  type        = list(string)
}

variable "log_archive_bucket_prefix" {
  description = "The log-archive bucket is <prefix>-<log-archive account ID>; the SCP protects it."
  type        = string
  default     = "aps-org-trail"
}
