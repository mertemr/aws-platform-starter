locals {
  is_local     = var.aws_endpoint != null
  default_tags = merge(var.tags, { Stack = "11-log-archive" })
}

data "aws_organizations_organization" "this" {}

module "org_trail" {
  source = "../../modules/org-trail"
  providers = {
    aws             = aws
    aws.log_archive = aws.log_archive
  }

  # Must match log_archive_bucket_prefix in 10-organization: the SCP protects this name.
  bucket_name     = "${var.name_prefix}-org-trail-${var.account_ids["log-archive"]}"
  organization_id = coalesce(var.organization_id, data.aws_organizations_organization.this.id)

  object_lock_mode = var.trail.object_lock_mode
  retention_days   = var.trail.retention_days
  expiration_days  = var.trail.expiration_days
  force_destroy    = var.trail.force_destroy
  enforce_tls      = var.trail.enforce_tls
}

output "trail_arn" {
  description = "Organization trail."
  value       = module.org_trail.trail_arn
}

output "log_bucket" {
  description = "Log-archive bucket."
  value       = module.org_trail.bucket_name
}
