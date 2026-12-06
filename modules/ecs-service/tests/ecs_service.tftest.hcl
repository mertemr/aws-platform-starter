mock_provider "aws" {
  override_during = plan

  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

variables {
  name                   = "example-app"
  cluster_arn            = "arn:aws:ecs:us-east-1:111111111111:cluster/dev"
  cluster_name           = "dev"
  vpc_id                 = "vpc-12345678"
  subnet_ids             = ["subnet-aaaa1111", "subnet-bbbb2222"]
  alb_security_group_id  = "sg-alb12345"
  listener_arn           = "arn:aws:elasticloadbalancing:us-east-1:111111111111:listener/app/dev/1/2"
  listener_rule_priority = 100
  host_headers           = ["app.example.com"]
  image                  = "111111111111.dkr.ecr.us-east-1.amazonaws.com/example-app:1.0.0"
  environment            = { APP_ENV = "dev" }
  secrets = {
    API_TOKEN    = "arn:aws:secretsmanager:us-east-1:111111111111:secret:example-app/api-token-AbCdEf"
    DB_PASSWORD  = "arn:aws:secretsmanager:us-east-1:111111111111:secret:example-app/db-XyZ123:password::"
    FEATURE_FLAG = "arn:aws:ssm:us-east-1:111111111111:parameter/example-app/feature-flag"
  }
}

run "spot_with_on_demand_base" {
  command = plan

  assert {
    condition     = join(",", sort([for s in aws_ecs_service.this.capacity_provider_strategy : "${s.capacity_provider}:${s.base}:${s.weight}"])) == "FARGATE:1:1,FARGATE_SPOT:0:3"
    error_message = "Default strategy: FARGATE base 1 weight 1, FARGATE_SPOT weight 3."
  }

  assert {
    condition     = one(aws_ecs_service.this.deployment_circuit_breaker).rollback
    error_message = "Failed deployments must roll back."
  }
}

run "secrets_are_injected_by_reference" {
  command = plan

  assert {
    condition     = jsondecode(aws_ecs_task_definition.this.container_definitions)[0].secrets[1] == { name = "DB_PASSWORD", valueFrom = "arn:aws:secretsmanager:us-east-1:111111111111:secret:example-app/db-XyZ123:password::" }
    error_message = "Secrets are passed as valueFrom references, JSON keys kept."
  }

  assert {
    condition     = !strcontains(aws_ecs_task_definition.this.container_definitions, "\"value\":\"arn:")
    error_message = "Secret ARNs must never land in plain environment values."
  }
}

run "execution_role_reads_exactly_the_secrets" {
  command = plan

  assert {
    condition = jsondecode(aws_iam_role_policy.execution_secrets[0].policy).Statement[0].Resource == [
      "arn:aws:secretsmanager:us-east-1:111111111111:secret:example-app/api-token-AbCdEf",
      "arn:aws:secretsmanager:us-east-1:111111111111:secret:example-app/db-XyZ123",
    ]
    error_message = "IAM resources are the secret ARNs with JSON-key suffixes stripped."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.execution_secrets[0].policy).Statement[1].Resource == ["arn:aws:ssm:us-east-1:111111111111:parameter/example-app/feature-flag"]
    error_message = "SSM parameters get ssm:GetParameters on their own ARN."
  }
}

run "hardened_container" {
  command = plan

  assert {
    condition     = jsondecode(aws_ecs_task_definition.this.container_definitions)[0].readonlyRootFilesystem
    error_message = "Read-only root filesystem by default."
  }

  assert {
    condition     = one(aws_ecs_task_definition.this.runtime_platform).cpu_architecture == "ARM64"
    error_message = "Graviton by default."
  }

  assert {
    condition     = one(aws_ecs_service.this.network_configuration).assign_public_ip == false
    error_message = "Tasks never get public IPs."
  }
}

run "memory_scaling_is_optional" {
  command = plan

  variables {
    autoscaling = { min_capacity = 2, max_capacity = 10, memory_target = 70 }
  }

  assert {
    condition     = length(aws_appautoscaling_policy.memory) == 1 && aws_appautoscaling_target.this.max_capacity == 10
    error_message = "Memory policy is added when a target is given."
  }
}

run "rejects_rule_without_conditions" {
  command = plan

  variables {
    host_headers = []
  }

  expect_failures = [aws_lb_listener_rule.this]
}

run "rejects_stop_timeout_beyond_spot_notice" {
  command = plan

  variables {
    stop_timeout_seconds = 120
  }

  expect_failures = [var.stop_timeout_seconds]
}

run "rejects_plaintext_secret" {
  command = plan

  variables {
    secrets = { TOKEN = "hunter2" }
  }

  expect_failures = [var.secrets]
}
