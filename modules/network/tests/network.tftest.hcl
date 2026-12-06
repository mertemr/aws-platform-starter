mock_provider "aws" {
  override_during = plan

  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
}

variables {
  name       = "dev"
  cidr_block = "10.10.0.0/16"
}

run "carves_non_overlapping_subnets" {
  command = plan

  assert {
    condition     = join(",", local.public_cidrs) == "10.10.0.0/24,10.10.1.0/24"
    error_message = "Public subnets are /24s at the bottom of the range."
  }

  assert {
    condition     = join(",", local.private_cidrs) == "10.10.16.0/20,10.10.32.0/20"
    error_message = "Private subnets are /20s above the public range."
  }

  assert {
    condition     = local.azs == tolist(["us-east-1a", "us-east-1b"])
    error_message = "Uses the first az_count zones."
  }
}

run "single_nat_serves_all_private_tables" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.this) == 1 && length(aws_route.private_nat) == 2
    error_message = "single mode: one NAT, a default route in every private table."
  }
}

run "per_az_nat" {
  command = plan

  variables {
    nat_mode = "per_az"
    az_count = 3
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3 && length(aws_route.private_nat) == 3
    error_message = "per_az mode: one NAT per AZ."
  }
}

run "no_nat" {
  command = plan

  variables {
    nat_mode                 = "none"
    flow_logs_retention_days = 0
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_route.private_nat) == 0 && length(aws_flow_log.this) == 0
    error_message = "none mode: no NAT and no private default route; flow logs off."
  }
}

run "explicit_azs" {
  command = plan

  variables {
    availability_zones = ["eu-west-1b", "eu-west-1c"]
  }

  assert {
    condition     = local.azs == tolist(["eu-west-1b", "eu-west-1c"])
    error_message = "Explicit AZs win."
  }
}

run "rejects_small_vpc" {
  command = plan

  variables {
    cidr_block = "10.10.0.0/24"
  }

  expect_failures = [var.cidr_block]
}
