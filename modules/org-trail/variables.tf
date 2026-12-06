variable "trail_name" {
  description = "Name of the organization trail."
  type        = string
  default     = "organization-trail"
}

variable "bucket_name" {
  description = "Log-archive bucket name (created in the log-archive account)."
  type        = string
}

variable "organization_id" {
  description = "Organization ID, for the bucket policy path of member-account logs."
  type        = string

  validation {
    condition     = can(regex("^o-[a-z0-9]{10,32}$", var.organization_id))
    error_message = "organization_id must look like o-xxxxxxxxxx."
  }
}

variable "object_lock_mode" {
  description = "COMPLIANCE: nobody can delete logs before retention ends, root included. GOVERNANCE: privileged principals can bypass (throwaway environments only)."
  type        = string
  default     = "COMPLIANCE"

  validation {
    condition     = contains(["COMPLIANCE", "GOVERNANCE"], var.object_lock_mode)
    error_message = "object_lock_mode must be COMPLIANCE or GOVERNANCE."
  }
}

variable "retention_days" {
  description = "Object Lock default retention."
  type        = number
  default     = 365

  validation {
    condition     = var.retention_days >= 1
    error_message = "retention_days must be at least 1."
  }
}

variable "transition_to_glacier_days" {
  description = "Move log objects to Glacier Flexible Retrieval after this many days."
  type        = number
  default     = 90
}

variable "expiration_days" {
  description = "Delete log objects after this many days. Must not be shorter than retention."
  type        = number
  default     = 730

  validation {
    condition     = var.expiration_days >= var.retention_days
    error_message = "expiration_days must be >= retention_days; Object Lock would refuse the expiry anyway."
  }
}

variable "enforce_tls" {
  description = "Deny non-TLS requests in the bucket policy."
  type        = bool
  default     = true
}

variable "force_destroy" {
  description = "Let Terraform empty the bucket on destroy (GOVERNANCE mode only). For throwaway environments."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}

variable "protection_tag" {
  description = "Tag that the protect-audit SCP uses to find audit KMS keys."
  type = object({
    key   = string
    value = string
  })
  default = {
    key   = "aps:protection"
    value = "audit"
  }
}
