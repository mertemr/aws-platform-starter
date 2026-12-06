variable "permission_sets" {
  description = "Permission sets keyed by name."
  type = map(object({
    description         = string
    session_duration    = optional(string, "PT4H")
    managed_policy_arns = optional(list(string), [])
    inline_policy       = optional(string)
  }))

  validation {
    condition     = alltrue([for ps in values(var.permission_sets) : can(regex("^PT([1-9]|1[0-2])H$", ps.session_duration))])
    error_message = "session_duration must be PT1H to PT12H."
  }

  validation {
    condition     = alltrue([for ps in values(var.permission_sets) : length(ps.managed_policy_arns) > 0 || ps.inline_policy != null])
    error_message = "Every permission set needs at least one managed policy or an inline policy."
  }
}

variable "groups" {
  description = "Identity Store groups keyed by display name. With an external IdP (SCIM) leave empty and reference synced groups by name in assignments."
  type        = map(object({ description = optional(string, "") }))
  default     = {}
}

variable "external_group_ids" {
  description = "Group IDs synced from an external IdP, keyed by the name used in assignments."
  type        = map(string)
  default     = {}
}

variable "assignments" {
  description = "Which group gets which permission set in which account, keyed by a static label (e.g. \"developers/dev\") so plans work before account IDs exist."
  type = map(object({
    group          = string
    permission_set = string
    account_id     = string
  }))
  default = {}

  validation {
    condition     = alltrue([for a in values(var.assignments) : a.account_id == null || can(regex("^[0-9]{12}$", a.account_id))])
    error_message = "assignments[*].account_id must be 12 digits."
  }
}

variable "tags" {
  description = "Extra tags for permission sets."
  type        = map(string)
  default     = {}
}
