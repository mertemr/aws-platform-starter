variable "name" {
  description = "Name prefix for network resources."
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR. A /16 leaves room for three /24 public and three /20 private subnets."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && tonumber(split("/", var.cidr_block)[1]) <= 18
    error_message = "cidr_block must be a valid IPv4 CIDR of /18 or larger."
  }
}

variable "az_count" {
  description = "Number of availability zones to span."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "availability_zones" {
  description = "Explicit AZ names. When empty, the first az_count available zones are used."
  type        = list(string)
  default     = []
}

variable "nat_mode" {
  description = "none: no egress from private subnets. single: one NAT gateway (cheap, one AZ is a single point of failure). per_az: one per AZ (production)."
  type        = string
  default     = "single"

  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_mode)
    error_message = "nat_mode must be none, single or per_az."
  }
}

variable "flow_logs_retention_days" {
  description = "VPC flow logs to CloudWatch Logs, kept this many days. 0 disables flow logs."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
