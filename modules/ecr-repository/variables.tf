variable "name" {
  description = "Repository name."
  type        = string
}

variable "image_tag_mutability" {
  description = "IMMUTABLE: a tag always means the same image, so a deploy is reproducible."
  type        = string
  default     = "IMMUTABLE"

  validation {
    condition     = contains(["IMMUTABLE", "MUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be IMMUTABLE or MUTABLE."
  }
}

variable "kms_key_arn" {
  description = "Encrypt with this KMS key. AES256 when null."
  type        = string
  default     = null
}

variable "keep_last_images" {
  description = "Images to keep (any tag). Older ones expire."
  type        = number
  default     = 30
}

variable "untagged_expire_days" {
  description = "Untagged images (build leftovers) expire after this many days."
  type        = number
  default     = 7
}

variable "pull_org_paths" {
  description = "Organization paths (aws:PrincipalOrgPaths) whose accounts may pull, e.g. [\"o-xxx/r-xxx/ou-xxx/*\"]."
  type        = list(string)
  default     = []
}

variable "push_principal_arns" {
  description = "Principals (CI roles) allowed to push, from any account."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
