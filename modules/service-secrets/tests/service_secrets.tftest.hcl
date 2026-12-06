mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
}

variables {
  environment = "dev"
  services = {
    example-app = ["api-token", "signing-key"]
    billing     = ["stripe-key"]
  }
}

run "one_container_per_secret" {
  command = plan

  assert {
    condition     = length(aws_secretsmanager_secret.this) == 3
    error_message = "Expected three secrets."
  }

  assert {
    condition     = aws_secretsmanager_secret.this["example-app/api-token"].name == "example-app/dev/api-token"
    error_message = "Names follow <service>/<environment>/<name>."
  }
}

run "no_values_are_managed" {
  command = plan

  assert {
    condition     = alltrue([for s in aws_secretsmanager_secret.this : s.recovery_window_in_days == 7])
    error_message = "Deleted secrets stay recoverable for a week by default."
  }
}

run "rejects_bad_names" {
  command = plan

  variables {
    services = { example-app = ["API_TOKEN"] }
  }

  expect_failures = [var.services]
}
