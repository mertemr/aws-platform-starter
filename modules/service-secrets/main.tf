# Secret containers and their KMS key. Terraform owns names, encryption and who may read;
# values are written outside Terraform (rotation, an operator, or scripts/seed-secrets.sh
# locally), so no Terraform plan or state ever holds them.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  secrets = merge([
    for service, names in var.services : {
      for n in names : "${service}/${n}" => { service = service, name = n }
    }
  ]...)
}

resource "aws_kms_key" "secrets" {
  description             = "Service secrets in ${var.environment}"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  tags                    = var.tags

  # Key use is delegated to IAM: a principal needs kms:Decrypt in its own policy (the ECS
  # execution role gets it from ecs-service). ReadOnlyAccess does not include it.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AccountAdministration"
      Effect    = "Allow"
      Principal = { AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root" }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

resource "aws_kms_alias" "secrets" {
  name          = "alias/service-secrets-${var.environment}"
  target_key_id = aws_kms_key.secrets.key_id
}

resource "aws_secretsmanager_secret" "this" {
  for_each = local.secrets

  name                    = "${each.value.service}/${var.environment}/${each.value.name}"
  description             = "${each.value.name} for ${each.value.service} (${var.environment}); value set outside Terraform"
  kms_key_id              = aws_kms_key.secrets.arn
  recovery_window_in_days = var.recovery_window_in_days
  tags                    = merge(var.tags, { Service = each.value.service })
}
