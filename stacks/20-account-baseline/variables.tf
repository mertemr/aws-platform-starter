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

variable "account_name" {
  description = "Short account name for resource names and tags."
  type        = string
}

variable "github_repository" {
  description = "Repository whose workflows deploy into this account (owner/name)."
  type        = string
}

variable "github_repository_ids" {
  description = "Numeric owner and repository IDs, when the repository uses immutable OIDC subjects. Null for the owner/name form."
  type        = object({ owner = string, repository = string })
  default     = null
}

variable "deploy_environments" {
  description = "GitHub environments allowed to apply in this account."
  type        = list(string)
}

variable "apply_policy_arns" {
  description = "Policies for the apply role. The SCP baseline is the ceiling above them."
  type        = list(string)
  default     = ["arn:aws:iam::aws:policy/AdministratorAccess"]
}

variable "create_plan_role" {
  description = "Create the pull-request plan role. Off for prod: pull request code must not get any prod credentials, and IAM, not the workflow file, has to enforce that."
  type        = bool
  default     = true
}

variable "ecr_push_repositories" {
  description = "When set, apply roles get only ECR push to these repositories instead of apply_policy_arns (the image release role)."
  type        = list(string)
  default     = []
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget for the account."
  type        = number
}

variable "service_budgets" {
  description = "Per-service monthly budgets on the Service cost allocation tag."
  type        = map(number)
  default     = {}
}

variable "budget_emails" {
  description = "Who gets budget alerts."
  type        = list(string)
}

variable "force_destroy_state" {
  description = "Allow destroying the state bucket with objects inside (throwaway environments)."
  type        = bool
  default     = false
}
