mock_provider "aws" {
  override_during = plan

  mock_data "aws_vpc" {
    defaults = { cidr_block = "10.10.0.0/16" }
  }
}

variables {
  name              = "dev"
  vpc_id            = "vpc-12345678"
  public_subnet_ids = ["subnet-aaaa1111", "subnet-bbbb2222"]
}

run "spot_heavy_default_strategy" {
  command = plan

  assert {
    condition     = length(aws_ecs_cluster_capacity_providers.this.default_capacity_provider_strategy) == 2
    error_message = "Default strategy mixes FARGATE and FARGATE_SPOT."
  }
}

run "http_only_without_certificate" {
  command = plan

  assert {
    condition     = length(aws_lb_listener.https) == 0 && length(aws_vpc_security_group_ingress_rule.https) == 0
    error_message = "No HTTPS listener without a certificate."
  }

  assert {
    condition     = aws_lb_listener.http.default_action[0].type == "fixed-response"
    error_message = "Unmatched requests get a 404."
  }
}

run "https_redirects_http" {
  command = plan

  variables {
    certificate_arn = "arn:aws:acm:us-east-1:111111111111:certificate/example"
  }

  assert {
    condition     = length(aws_lb_listener.https) == 1 && aws_lb_listener.https[0].ssl_policy == "ELBSecurityPolicy-TLS13-1-2-2021-06"
    error_message = "HTTPS listener with a TLS 1.3 policy."
  }

  assert {
    condition     = aws_lb_listener.http.default_action[0].type == "redirect"
    error_message = "HTTP must redirect to HTTPS."
  }
}

run "alb_hardening" {
  command = plan

  assert {
    condition     = aws_lb.this.drop_invalid_header_fields && aws_lb.this.enable_deletion_protection
    error_message = "ALB drops invalid headers and is deletion-protected by default."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.to_vpc.cidr_ipv4 == "10.10.0.0/16"
    error_message = "ALB egress is limited to the VPC."
  }
}

run "rejects_single_subnet" {
  command = plan

  variables {
    public_subnet_ids = ["subnet-aaaa1111"]
  }

  expect_failures = [var.public_subnet_ids]
}
