variable "service_access_principals" {
  description = "AWS services trusted to act across the organization."
  type        = list(string)
  default = [
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "sso.amazonaws.com",
  ]
}

variable "enabled_policy_types" {
  description = "Organization policy types to enable on the root."
  type        = list(string)
  default     = ["SERVICE_CONTROL_POLICY"]
}

variable "organizational_units" {
  description = <<-EOT
    OUs keyed by path. A path names its parents: "Workloads/Prod" is the OU "Prod" under
    "Workloads". Parents must be declared too. Up to three levels.
  EOT
  type        = set(string)

  validation {
    condition     = alltrue([for p in var.organizational_units : length(split("/", p)) <= 3])
    error_message = "OU paths can be at most three levels deep."
  }

  validation {
    condition = alltrue([
      for p in var.organizational_units :
      length(split("/", p)) == 1 || contains(var.organizational_units, join("/", slice(split("/", p), 0, length(split("/", p)) - 1)))
    ])
    error_message = "Every nested OU needs its parent path declared too."
  }
}

variable "accounts" {
  description = "Member accounts keyed by name. `ou` is an OU path from organizational_units."
  type = map(object({
    email             = string
    ou                = string
    close_on_deletion = optional(bool, false)
    tags              = optional(map(string), {})
  }))
  default = {}

  validation {
    condition     = alltrue([for a in values(var.accounts) : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", a.email))])
    error_message = "Every account needs a valid email address."
  }

  validation {
    condition     = length(distinct([for a in values(var.accounts) : lower(a.email)])) == length(var.accounts)
    error_message = "Account emails must be unique."
  }
}

variable "account_access_role_name" {
  description = "Role Organizations creates in each new account for the management account."
  type        = string
  default     = "OrganizationAccountAccessRole"
}

variable "tags" {
  description = "Extra tags for OUs and accounts."
  type        = map(string)
  default     = {}
}
