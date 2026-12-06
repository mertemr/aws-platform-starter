variable "account_id" {
  description = "Account the budgets belong to. Required: the API needs it, and Floci cannot infer it."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be 12 digits."
  }
}

variable "name_prefix" {
  description = "Prefix for budget names."
  type        = string
}

variable "monthly_limit_usd" {
  description = "Monthly cost budget for the whole account."
  type        = number

  validation {
    condition     = var.monthly_limit_usd > 0
    error_message = "monthly_limit_usd must be positive."
  }
}

variable "alerts" {
  description = "Alert thresholds in percent of the limit, on actual and on forecasted spend."
  type = list(object({
    threshold = number
    type      = string
  }))
  default = [
    { threshold = 80, type = "FORECASTED" },
    { threshold = 100, type = "FORECASTED" },
    { threshold = 100, type = "ACTUAL" },
  ]

  validation {
    condition     = alltrue([for a in var.alerts : contains(["ACTUAL", "FORECASTED"], a.type) && a.threshold > 0])
    error_message = "alerts: type ACTUAL or FORECASTED, threshold > 0."
  }
}

variable "tag_budgets" {
  description = "Extra monthly budgets scoped to a cost allocation tag, e.g. per service or team."
  type = map(object({
    tag_key   = string
    tag_value = string
    limit_usd = number
  }))
  default = {}
}

variable "notification_emails" {
  description = "Email subscribers for every alert."
  type        = list(string)
  default     = []
}

variable "sns_topic_arns" {
  description = "SNS topics for every alert (chat integrations, paging)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
