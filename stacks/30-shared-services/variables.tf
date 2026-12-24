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

variable "organization" {
  description = "Organization IDs from 10-organization: { id, root_id, ou_ids }."
  type = object({
    id      = string
    root_id = string
    ou_ids  = map(string)
  })
}

variable "repositories" {
  description = "ECR repositories to create; each is pullable by the Workloads OU."
  type        = list(string)
}

variable "image_tag_mutability" {
  description = "IMMUTABLE in real accounts. Local runs may re-push the same tag."
  type        = string
  default     = "IMMUTABLE"
}
