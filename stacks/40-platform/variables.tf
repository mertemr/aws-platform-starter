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

variable "assume_role_arn" {
  description = "Role to assume in the target account. Null when the credentials already belong to it (CI via GitHub OIDC)."
  type        = string
  default     = null
}

variable "environment" {
  description = "Environment name (dev, prod)."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR for this environment."
  type        = string
}

variable "az_count" {
  description = "Availability zones to span."
  type        = number
  default     = 2
}

variable "nat_mode" {
  description = "none, single (dev) or per_az (prod)."
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate for the shared ALB. Null serves HTTP only (local emulator)."
  type        = string
  default     = null
}

variable "alb_deletion_protection" {
  description = "Protect the shared ALB from deletion."
  type        = bool
  default     = true
}

variable "service_secrets" {
  description = "Secret containers to create per service; values are set outside Terraform."
  type        = map(list(string))
  default     = {}
}

variable "secret_recovery_window_days" {
  description = "Recovery window for deleted secrets; 0 for throwaway environments."
  type        = number
  default     = 7
}
