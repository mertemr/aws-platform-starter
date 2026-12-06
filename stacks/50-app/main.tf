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

# --- Secrets --------------------------------------------------------------------------
# The values are generated as ephemeral values and written with write-only arguments, so they
# never appear in plan output or state. Bump the version to rotate.

ephemeral "random_password" "api_token" {
  length  = 40
  special = false
}

resource "aws_secretsmanager_secret" "api_token" {
  name                    = "${local.service}/${var.environment}/api-token"
  description             = "API token for ${local.service}"
  recovery_window_in_days = local.is_local ? 0 : 7
}

resource "aws_secretsmanager_secret_version" "api_token" {
  secret_id                = aws_secretsmanager_secret.api_token.id
  secret_string_wo         = ephemeral.random_password.api_token.result
  secret_string_wo_version = 1
}

ephemeral "random_password" "signing_key" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "signing_key" {
  name             = "/${local.service}/${var.environment}/signing-key"
  description      = "Signing key for ${local.service}"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.signing_key.result
  value_wo_version = 1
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
    API_TOKEN   = aws_secretsmanager_secret.api_token.arn
    SIGNING_KEY = aws_ssm_parameter.signing_key.arn
  }

  tags = { Service = local.service }

  depends_on = [aws_secretsmanager_secret_version.api_token]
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
