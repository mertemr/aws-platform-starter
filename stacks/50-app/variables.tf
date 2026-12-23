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

variable "account_ids" {
  description = "Account IDs keyed by name; the image comes from shared-services."
  type        = map(string)
}

variable "image_tag" {
  description = "Image tag to deploy (the CI build's version)."
  type        = string
}

variable "image_registry_domain" {
  description = "Registry domain after the account ID. Null means the real ECR domain of the region."
  type        = string
  default     = null
}

variable "hostname" {
  description = "Host header the shared ALB routes to this service."
  type        = string
}

variable "listener_port" {
  description = "Shared ALB listener to attach to: 443 with HTTPS, 80 on the local emulator."
  type        = number
  default     = 443
}

variable "architecture" {
  description = "ARM64 on AWS (Graviton). Local runs use the Docker host's architecture."
  type        = string
  default     = "ARM64"
}

variable "desired_count" {
  description = "Initial task count."
  type        = number
  default     = 3
}

variable "autoscaling" {
  description = "Service autoscaling bounds and targets."
  type = object({
    min_capacity  = number
    max_capacity  = number
    cpu_target    = optional(number, 60)
    memory_target = optional(number)
  })
}

variable "capacity" {
  description = "On-demand base and FARGATE:FARGATE_SPOT weights."
  type = object({
    on_demand_base   = optional(number, 1)
    on_demand_weight = optional(number, 1)
    spot_weight      = optional(number, 3)
  })
  default = {}
}

variable "log_level" {
  description = "Application log level (configuration, not a secret)."
  type        = string
  default     = "info"
}
