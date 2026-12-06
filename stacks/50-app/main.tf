# The example service on the shared platform. Platform resources are found by name and tag
# instead of remote state, so this stack needs nothing but the account it runs in.

locals {
  is_local     = var.aws_endpoint != null
  service      = "example-app"
  platform     = "${var.name_prefix}-${var.environment}"
  default_tags = merge(var.tags, { Stack = "50-app", Environment = var.environment, Service = local.service })

  registry = "${var.account_ids["shared-services"]}.${coalesce(var.image_registry_domain, "dkr.ecr.${var.region}.amazonaws.com")}"
}

# --- Platform lookups ---------------------------------------------------------------

data "aws_ecs_cluster" "this" {
  cluster_name = local.platform
}

data "aws_lb" "shared" {
  name = local.platform
}

data "aws_lb_listener" "shared" {
  load_balancer_arn = data.aws_lb.shared.arn
  port              = var.listener_port
}

data "aws_security_group" "alb" {
  name = "${local.platform}-alb"
}

data "aws_vpc" "this" {
  tags = { Name = local.platform }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }
  tags = { Tier = "private" }
}

# --- Secrets and configuration --------------------------------------------------------
# Secret containers and their key come from 40-platform; values are set outside Terraform.
# This stack only reads metadata, so a plan never needs (or gets) the values.

data "aws_secretsmanager_secret" "api_token" {
  name = "${local.service}/${var.environment}/api-token"
}

data "aws_secretsmanager_secret" "signing_key" {
  name = "${local.service}/${var.environment}/signing-key"
}

# Non-secret configuration lives in Parameter Store and is injected the same way.
resource "aws_ssm_parameter" "log_level" {
  name        = "/${local.service}/${var.environment}/log-level"
  description = "Log level for ${local.service}"
  type        = "String"
  value       = var.log_level
}

# --- Service --------------------------------------------------------------------------

module "service" {
  source = "../../modules/ecs-service"

  name         = local.service
  cluster_arn  = data.aws_ecs_cluster.this.arn
  cluster_name = data.aws_ecs_cluster.this.cluster_name
  vpc_id       = data.aws_vpc.this.id
  subnet_ids   = data.aws_subnets.private.ids

  alb_security_group_id  = data.aws_security_group.alb.id
  listener_arn           = data.aws_lb_listener.shared.arn
  listener_rule_priority = 100
  host_headers           = [var.hostname]

  image          = "${local.registry}/${local.service}:${var.image_tag}"
  container_port = 8080
  architecture   = var.architecture
  desired_count  = var.desired_count
  capacity       = var.capacity
  autoscaling    = var.autoscaling

  environment = {
    APP_ENV          = var.environment
    SECRET_ENV_NAMES = "API_TOKEN,SIGNING_KEY"
  }

  secrets = {
    API_TOKEN   = data.aws_secretsmanager_secret.api_token.arn
    SIGNING_KEY = data.aws_secretsmanager_secret.signing_key.arn
    LOG_LEVEL   = aws_ssm_parameter.log_level.arn
  }
  secrets_kms_key_arns = distinct([data.aws_secretsmanager_secret.api_token.kms_key_id, data.aws_secretsmanager_secret.signing_key.kms_key_id])

  tags = { Service = local.service }
}

output "url" {
  description = "Where the service answers (send the Host header)."
  value       = "http://${data.aws_lb.shared.dns_name} (Host: ${var.hostname})"
}

output "service_name" {
  description = "ECS service name."
  value       = module.service.service_name
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = data.aws_ecs_cluster.this.cluster_name
}
