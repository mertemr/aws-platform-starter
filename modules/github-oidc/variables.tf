variable "create_provider" {
  description = "Create the account's GitHub OIDC provider. Set false when another stack already owns it."
  type        = bool
  default     = true
}

variable "provider_arn" {
  description = "Existing provider ARN, when create_provider is false."
  type        = string
  default     = null
}

variable "roles" {
  description = <<-EOT
    CI roles keyed by role name.
    mode = "plan":  trusted for pull requests of the repository; read-only plus state locking.
    mode = "apply": trusted only for jobs bound to one of `environments`, so GitHub environment
                    protection rules (required reviewers) gate every apply.
  EOT
  type = map(object({
    repository           = string
    mode                 = string
    environments         = optional(list(string), [])
    policy_arns          = optional(list(string), [])
    inline_policy        = optional(string)
    state_bucket_arn     = optional(string)
    max_session_duration = optional(number, 3600)
  }))

  validation {
    condition     = alltrue([for r in values(var.roles) : can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", r.repository))])
    error_message = "repository must be an exact owner/name; wildcards would trust other repositories."
  }

  validation {
    condition     = alltrue([for r in values(var.roles) : contains(["plan", "apply"], r.mode)])
    error_message = "mode must be plan or apply."
  }

  validation {
    condition     = alltrue([for r in values(var.roles) : r.mode == "plan" || (length(r.environments) > 0 && alltrue([for e in r.environments : can(regex("^[A-Za-z0-9_.-]+$", e))]))])
    error_message = "apply roles need at least one exact environment name."
  }
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
