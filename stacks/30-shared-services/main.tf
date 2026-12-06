# Images are built once, pushed here, and pulled by every workload account. Promotion from
# dev to prod is a tag on the same digest, not a rebuild.

locals {
  is_local     = var.aws_endpoint != null
  default_tags = merge(var.tags, { Stack = "30-shared-services" })

  workloads_path = "${var.organization.id}/${var.organization.root_id}/${var.organization.ou_ids["Workloads"]}/*"
}

module "ecr" {
  source   = "../../modules/ecr-repository"
  for_each = toset(var.repositories)

  name                 = each.key
  image_tag_mutability = var.image_tag_mutability
  pull_org_paths       = [local.workloads_path]
  push_principal_arns  = ["arn:aws:iam::${var.account_id}:role/${var.name_prefix}-gh-apply-release"]
  tags                 = { Service = each.key }
}

output "repository_urls" {
  description = "Repository URLs keyed by name."
  value       = { for k, r in module.ecr : k => r.repository_url }
}
