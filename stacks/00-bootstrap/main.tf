locals {
  is_local     = var.aws_endpoint != null
  default_tags = merge(var.tags, { Stack = "00-bootstrap" })
}

module "state" {
  source = "../../modules/state-backend"

  bucket_name   = "${var.name_prefix}-tfstate-${var.account_id}"
  force_destroy = local.is_local
}

output "state_bucket" {
  description = "Bucket that holds the landing-zone state."
  value       = module.state.backend_config
}
