variable "name" {
  description = "Cluster and load balancer name."
  type        = string
}

variable "vpc_id" {
  description = "VPC for the load balancer security group."
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets for the internet-facing load balancer, one per AZ."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_ids) >= 2
    error_message = "An ALB needs subnets in at least two AZs."
  }
}

variable "default_capacity_provider_strategy" {
  description = "Strategy for services that do not set their own."
  type = list(object({
    capacity_provider = string
    base              = optional(number, 0)
    weight            = number
  }))
  default = [
    { capacity_provider = "FARGATE", base = 1, weight = 1 },
    { capacity_provider = "FARGATE_SPOT", weight = 3 },
  ]
}

variable "container_insights" {
  description = "Container Insights level: disabled, enabled or enhanced."
  type        = string
  default     = "enabled"

  validation {
    condition     = contains(["disabled", "enabled", "enhanced"], var.container_insights)
    error_message = "container_insights must be disabled, enabled or enhanced."
  }
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. When null the ALB serves plain HTTP (local emulator only)."
  type        = string
  default     = null
}

variable "ingress_cidr_blocks" {
  description = "Who may reach the load balancer."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "ssl_policy" {
  description = "TLS policy for the HTTPS listener."
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
}

variable "deletion_protection" {
  description = "Protect the load balancer from deletion."
  type        = bool
  default     = true
}

variable "access_logs_bucket" {
  description = "S3 bucket for ALB access logs. Disabled when null."
  type        = string
  default     = null
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
