variable "environment" {
  description = "Environment name, part of every secret name."
  type        = string
}

variable "services" {
  description = "Secret names per service, e.g. { example-app = [\"api-token\"] }. Names become <service>/<environment>/<name>."
  type        = map(list(string))

  validation {
    condition     = alltrue(flatten([for names in values(var.services) : [for n in names : can(regex("^[a-z0-9-]+$", n))]]))
    error_message = "Secret names: lowercase letters, digits and hyphens."
  }
}

variable "recovery_window_in_days" {
  description = "Days a deleted secret can be restored. 0 deletes at once (throwaway environments)."
  type        = number
  default     = 7
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
