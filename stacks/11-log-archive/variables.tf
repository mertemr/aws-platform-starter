variable "aws_endpoint" {
  description = "Emulator endpoint (Floci) or null for real AWS. No default on purpose: every run states its target."
  type        = string
  nullable    = true

  validation {
    condition     = var.aws_endpoint == null || can(regex("^https://(localhost|127\\.0\\.0\\.1|aps-floci)(:[0-9]+)?$", var.aws_endpoint))
    error_message = "aws_endpoint must be null (real AWS) or a local emulator HTTPS URL."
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

variable "account_ids" {
  description = "Account IDs keyed by name, from 10-organization (scripts/tf.sh passes them)."
  type        = map(string)
}

variable "member_role_name" {
  description = "Role the landing-zone deployer assumes in member accounts."
  type        = string
}

variable "organization_id" {
  description = "Organization ID. Looked up when null."
  type        = string
  default     = null
}

variable "trail" {
  description = "Log retention settings."
  type = object({
    object_lock_mode = string
    retention_days   = number
    expiration_days  = number
    force_destroy    = bool
    enforce_tls      = bool
  })
}
