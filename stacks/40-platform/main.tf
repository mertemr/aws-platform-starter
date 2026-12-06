# Per-environment runtime: network, ECS cluster with Fargate and Fargate Spot, shared ALB, and
# the secret containers services read at start.

locals {
  is_local     = var.aws_endpoint != null
  name         = "${var.name_prefix}-${var.environment}"
  default_tags = merge(var.tags, { Stack = "40-platform", Environment = var.environment })
}

module "network" {
  source = "../../modules/network"

  name       = local.name
  cidr_block = var.vpc_cidr
  az_count   = var.az_count
  nat_mode   = var.nat_mode
}

module "cluster" {
  source = "../../modules/ecs-cluster"

  name                = local.name
  vpc_id              = module.network.vpc_id
  public_subnet_ids   = module.network.public_subnet_ids
  certificate_arn     = var.certificate_arn
  deletion_protection = var.alb_deletion_protection
}

module "secrets" {
  source = "../../modules/service-secrets"

  environment             = var.environment
  services                = var.service_secrets
  recovery_window_in_days = var.secret_recovery_window_days
}

output "secret_arns" {
  description = "Secret ARNs keyed by <service>/<name>."
  value       = module.secrets.secret_arns
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.network.vpc_id
}

output "private_subnet_ids" {
  description = "Subnets for tasks."
  value       = module.network.private_subnet_ids
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = module.cluster.cluster_name
}

output "alb_dns_name" {
  description = "Shared ALB DNS name."
  value       = module.cluster.alb_dns_name
}
