variable "name" {
  description = "Service name; also names the task family, roles, log group and target group."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,26}$", var.name))
    error_message = "name: lowercase letters, digits and hyphens, at most 27 characters (target group names are capped at 32)."
  }
}

variable "cluster_arn" {
  description = "ECS cluster ARN."
  type        = string
}

variable "cluster_name" {
  description = "ECS cluster name (for the autoscaling resource ID)."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the tasks and target group."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the tasks."
  type        = list(string)
}

variable "alb_security_group_id" {
  description = "Security group of the shared ALB; only it may reach the tasks."
  type        = string
}

variable "listener_arn" {
  description = "Listener of the shared ALB to attach the routing rule to."
  type        = string
}

variable "listener_rule_priority" {
  description = "Rule priority on the shared listener; unique per listener."
  type        = number

  validation {
    condition     = var.listener_rule_priority >= 1 && var.listener_rule_priority <= 50000
    error_message = "listener_rule_priority must be 1-50000."
  }
}

variable "host_headers" {
  description = "Route requests with these Host headers to the service."
  type        = list(string)
  default     = []
}

variable "path_patterns" {
  description = "Route requests with these paths to the service."
  type        = list(string)
  default     = []
}

variable "image" {
  description = "Container image, ideally pinned by tag or digest."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
  default     = 8080
}

variable "cpu" {
  description = "Task CPU units."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory (MiB)."
  type        = number
  default     = 512
}

variable "architecture" {
  description = "ARM64 (Graviton, cheaper) or X86_64."
  type        = string
  default     = "ARM64"

  validation {
    condition     = contains(["ARM64", "X86_64"], var.architecture)
    error_message = "architecture must be ARM64 or X86_64."
  }
}

variable "environment" {
  description = "Plain environment variables."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Secrets injected as environment variables at start: name => Secrets Manager or SSM parameter ARN. The execution role can read exactly these."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for arn in values(var.secrets) : can(regex("^arn:aws[a-z-]*:(secretsmanager|ssm):", arn))])
    error_message = "secrets values must be Secrets Manager or SSM parameter ARNs."
  }
}

variable "secrets_kms_key_arns" {
  description = "Customer-managed KMS keys that encrypt the secrets, if any."
  type        = list(string)
  default     = []
}

variable "task_role_policy_json" {
  description = "IAM policy for the application itself (the task role). No permissions when null."
  type        = string
  default     = null
}

variable "capacity" {
  description = "On-demand base and FARGATE:FARGATE_SPOT weights. Base tasks are always on-demand."
  type = object({
    on_demand_base   = optional(number, 1)
    on_demand_weight = optional(number, 1)
    spot_weight      = optional(number, 3)
  })
  default = {}

  validation {
    condition     = var.capacity.on_demand_weight + var.capacity.spot_weight > 0
    error_message = "At least one weight must be positive."
  }
}

variable "desired_count" {
  description = "Initial task count. Autoscaling owns it afterwards."
  type        = number
  default     = 2
}

variable "autoscaling" {
  description = "Target tracking on CPU and memory."
  type = object({
    min_capacity  = number
    max_capacity  = number
    cpu_target    = optional(number, 60)
    memory_target = optional(number)
  })
  default = { min_capacity = 2, max_capacity = 6 }

  validation {
    condition     = var.autoscaling.min_capacity >= 1 && var.autoscaling.max_capacity >= var.autoscaling.min_capacity
    error_message = "Need 1 <= min_capacity <= max_capacity."
  }
}

variable "health_check_path" {
  description = "Target group health check path."
  type        = string
  default     = "/healthz"
}

variable "stop_timeout_seconds" {
  description = "Grace period after SIGTERM. Below the two-minute Spot notice."
  type        = number
  default     = 30

  validation {
    condition     = var.stop_timeout_seconds >= 2 && var.stop_timeout_seconds <= 110
    error_message = "stop_timeout_seconds must fit inside the 120-second Spot interruption notice (max 110)."
  }
}

variable "deregistration_delay_seconds" {
  description = "Connection draining on the target group. Below the Spot notice."
  type        = number
  default     = 30
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention."
  type        = number
  default     = 30
}

variable "readonly_root_filesystem" {
  description = "Mount the container root filesystem read-only."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
