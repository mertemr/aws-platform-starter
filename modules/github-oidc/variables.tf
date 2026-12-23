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
                    Takes no extra policies: anything a PR can trigger stays read-only.
    mode = "apply": trusted only for jobs bound to one of `environments`, so GitHub environment
                    protection rules (required reviewers) gate every apply.
    repository_ids: numeric owner and repository IDs. Set them when the repository uses immutable
                    subjects, leave them out when it does not (see the README).
    state_bucket_arn must be known at plan time (build it from the bucket name).
  EOT
  type = map(object({
    repository           = string
    repository_ids       = optional(object({ owner = string, repository = string }))
    mode                 = string
    environments         = optional(list(string), [])
    policy_arns          = optional(list(string), [])
    inline_policy        = optional(string)
    state_bucket_arn     = optional(string)
    state_key_prefixes   = optional(list(string), [""])
    max_session_duration = optional(number, 3600)
  }))

  validation {
    condition     = alltrue([for r in values(var.roles) : can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", r.repository))])
    error_message = "repository must be an exact owner/name; wildcards would trust other repositories."
  }

  validation {
    condition = alltrue([
      for r in values(var.roles) : r.repository_ids == null ? true :
      can(regex("^[0-9]+$", r.repository_ids.owner)) && can(regex("^[0-9]+$", r.repository_ids.repository))
    ])
    error_message = "repository_ids must be numeric GitHub IDs."
  }

  validation {
    condition     = alltrue([for r in values(var.roles) : contains(["plan", "apply"], r.mode)])
    error_message = "mode must be plan or apply."
  }

  validation {
    condition     = alltrue([for r in values(var.roles) : r.mode == "apply" || (length(r.policy_arns) == 0 && r.inline_policy == null)])
    error_message = "plan roles cannot take policy_arns or inline_policy; they get ReadOnlyAccess and state locking only."
  }

  validation {
    # A prefix must end in "/" so "app/" cannot also match "app-secrets/". IAM wildcards are refused.
    condition     = alltrue([for r in values(var.roles) : alltrue([for p in r.state_key_prefixes : can(regex("^([A-Za-z0-9_.=-]+/)*$", p))])])
    error_message = "state_key_prefixes must be \"\" (whole bucket) or folder paths ending in \"/\", without wildcards."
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
