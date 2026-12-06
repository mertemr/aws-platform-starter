variable "name_prefix" {
  description = "Prefix for policy names."
  type        = string
  default     = "baseline"
}

variable "enabled" {
  description = "Policies to create. Adopt them one at a time by listing only some."
  type        = set(string)
  default     = ["deny-leave-organization", "region-allow-list", "protect-audit", "deny-root"]

  validation {
    condition     = length(setsubtract(var.enabled, ["deny-leave-organization", "region-allow-list", "protect-audit", "deny-root"])) == 0
    error_message = "Known policies: deny-leave-organization, region-allow-list, protect-audit, deny-root."
  }
}

variable "targets" {
  description = <<-EOT
    Where to attach each policy: policy name => { label => root, OU or account ID }.
    Labels are static names chosen by the caller ("root", "workloads"), so the plan works
    even when the IDs are only known after apply.
  EOT
  type        = map(map(string))

  validation {
    condition = alltrue(flatten([
      for ids in values(var.targets) : [for id in values(ids) : id == null || can(regex("^(r-[0-9a-z]{4,32}|ou-[0-9a-z]{4,32}-[a-z0-9]{8,32}|[0-9]{12})$", id))]
    ]))
    error_message = "Targets must be root (r-...), OU (ou-...) or 12-digit account IDs."
  }
}

variable "allowed_regions" {
  description = "Regions where regional services may be used."
  type        = list(string)

  validation {
    condition     = length(var.allowed_regions) > 0
    error_message = "allowed_regions cannot be empty: that would deny every regional service."
  }
}

variable "global_service_actions" {
  description = "Actions exempt from the region allow-list because they are global or served from us-east-1."
  type        = list(string)
  default = [
    "account:*", "acm:*", "aws-marketplace:*", "aws-portal:*", "budgets:*", "ce:*",
    "cloudfront:*", "cur:*", "globalaccelerator:*", "health:*", "iam:*", "identitystore:*",
    "organizations:*", "pricing:*", "route53:*", "route53domains:*",
    "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:PutAccountPublic*", "shield:*",
    "sso:*", "sts:*", "support:*", "trustedadvisor:*", "waf:*", "wafv2:*",
  ]
}

variable "exempt_principal_arns" {
  description = <<-EOT
    Role ARN patterns not bound by region-allow-list and protect-audit: break-glass and the
    landing-zone deployer. Exemption is by name, so protect-audit also stops everyone else from
    creating, editing or deleting roles that match these patterns.
  EOT
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for a in var.exempt_principal_arns : can(regex("^arn:aws[a-z-]*:iam::(\\*|[0-9]{12}):role/[A-Za-z0-9+=,.@_/-]+$", a))])
    error_message = "Exempt principals must be role ARNs with an exact role name (an account wildcard is allowed, a name wildcard is not)."
  }
}

variable "protection_tag" {
  description = "Tag key and value that mark audit resources (the trail KMS key). Tagged resources cannot be disabled, deleted, re-keyed or untagged by anyone but exempt principals."
  type = object({
    key   = string
    value = string
  })
  default = {
    key   = "aps:protection"
    value = "audit"
  }
}

variable "protected_bucket_arns" {
  description = "Log-archive buckets nobody but exempt principals may reconfigure or delete."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags for the policies."
  type        = map(string)
  default     = {}
}
