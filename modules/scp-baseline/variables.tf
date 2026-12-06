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
  description = "Root, OU or account IDs to attach each policy to, keyed by policy name."
  type        = map(list(string))

  validation {
    condition = alltrue(flatten([
      for ids in values(var.targets) : [for id in ids : can(regex("^(r-[0-9a-z]{4,32}|ou-[0-9a-z]{4,32}-[a-z0-9]{8,32}|[0-9]{12})$", id))]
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
    "kms:*", "organizations:*", "pricing:*", "route53:*", "route53domains:*",
    "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:PutAccountPublic*", "shield:*",
    "sso:*", "sts:*", "support:*", "trustedadvisor:*", "waf:*", "wafv2:*",
  ]
}

variable "exempt_principal_arns" {
  description = "Principals (ARN patterns) not bound by region-allow-list and protect-audit: break-glass and the landing-zone deployer."
  type        = list(string)
  default     = []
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
