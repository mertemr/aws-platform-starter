mock_provider "aws" {
  override_during = plan

  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com" }
  }
}

variables {
  roles = {
    gh-plan = {
      repository         = "example-org/aws-platform-starter"
      mode               = "plan"
      state_bucket_arn   = "arn:aws:s3:::aps-tfstate-111111111111"
      state_key_prefixes = ["platform/", "app/"]
    }
    gh-apply-prod = {
      repository       = "example-org/aws-platform-starter"
      mode             = "apply"
      environments     = ["prod"]
      policy_arns      = ["arn:aws:iam::aws:policy/AdministratorAccess"]
      state_bucket_arn = "arn:aws:s3:::aps-tfstate-111111111111"
    }
  }
}

run "plan_role_trusts_pull_requests_only" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role.this["gh-plan"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == ["repo:example-org/aws-platform-starter:pull_request"]
    error_message = "Plan role must trust only pull_request tokens."
  }

  assert {
    condition     = jsondecode(aws_iam_role.this["gh-plan"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:aud"] == "sts.amazonaws.com"
    error_message = "Audience must be pinned."
  }

  assert {
    condition     = contains(keys(aws_iam_role_policy_attachment.this), "gh-plan/arn:aws:iam::aws:policy/ReadOnlyAccess")
    error_message = "Plan role gets ReadOnlyAccess."
  }
}

run "plan_role_can_lock_but_not_write_state" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role_policy.state["gh-plan"].policy).Statement[1].Action == ["s3:GetObject"]
    error_message = "Plan role must only read state objects."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.state["gh-plan"].policy).Statement[2].Resource == ["arn:aws:s3:::aps-tfstate-111111111111/platform/*.tflock", "arn:aws:s3:::aps-tfstate-111111111111/app/*.tflock"]
    error_message = "Plan role may only write lock files under its prefixes."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.state["gh-plan"].policy).Statement[1].Resource == ["arn:aws:s3:::aps-tfstate-111111111111/platform/*", "arn:aws:s3:::aps-tfstate-111111111111/app/*"]
    error_message = "Plan role reads only state under its prefixes."
  }
}

run "plan_role_cannot_read_secret_values" {
  command = plan

  assert {
    condition     = keys(aws_iam_role_policy.deny_secret_values) == ["gh-plan"]
    error_message = "Only plan roles get the secret-value deny."
  }

  assert {
    condition     = contains(jsondecode(aws_iam_role_policy.deny_secret_values["gh-plan"].policy).Statement[0].Action, "secretsmanager:GetSecretValue")
    error_message = "GetSecretValue must be denied."
  }
}

run "apply_role_bound_to_environment" {
  command = plan

  assert {
    condition     = output.subjects["gh-apply-prod"] == ["repo:example-org/aws-platform-starter:environment:prod"]
    error_message = "Apply role must trust only its environment."
  }

  assert {
    condition     = !contains(keys(aws_iam_role_policy_attachment.this), "gh-apply-prod/arn:aws:iam::aws:policy/ReadOnlyAccess")
    error_message = "Apply role gets only the policies it is given."
  }
}

run "immutable_subjects_carry_the_ids" {
  command = plan

  variables {
    roles = {
      gh-plan = {
        repository     = "example-org/aws-platform-starter"
        repository_ids = { owner = "123456", repository = "7890123" }
        mode           = "plan"
      }
      gh-apply-prod = {
        repository     = "example-org/aws-platform-starter"
        repository_ids = { owner = "123456", repository = "7890123" }
        mode           = "apply"
        environments   = ["prod"]
      }
    }
  }

  assert {
    condition     = join(",", output.subjects["gh-plan"]) == "repo:example-org@123456/aws-platform-starter@7890123:pull_request"
    error_message = "Plan role must trust only the immutable pull_request subject."
  }

  assert {
    condition     = join(",", output.subjects["gh-apply-prod"]) == "repo:example-org@123456/aws-platform-starter@7890123:environment:prod"
    error_message = "Apply role must trust only the immutable environment subject."
  }
}

run "reuses_existing_provider" {
  command = plan

  variables {
    create_provider = false
    provider_arn    = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition     = length(aws_iam_openid_connect_provider.github) == 0
    error_message = "No provider is created when one exists."
  }
}

run "rejects_wildcard_repository" {
  command = plan

  variables {
    roles = { bad = { repository = "example-org/*", mode = "plan" } }
  }

  expect_failures = [var.roles]
}

run "rejects_wildcard_repository_id" {
  command = plan

  variables {
    roles = { bad = { repository = "example-org/repo", repository_ids = { owner = "123456", repository = "*" }, mode = "plan" } }
  }

  expect_failures = [var.roles]
}

run "rejects_extra_policies_on_plan_role" {
  command = plan

  variables {
    roles = { bad = { repository = "example-org/repo", mode = "plan", policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"] } }
  }

  expect_failures = [var.roles]
}

run "rejects_prefix_without_slash" {
  command = plan

  variables {
    roles = { bad = { repository = "example-org/repo", mode = "plan", state_bucket_arn = "arn:aws:s3:::b", state_key_prefixes = ["app"] } }
  }

  expect_failures = [var.roles]
}

run "rejects_apply_without_environment" {
  command = plan

  variables {
    roles = { bad = { repository = "example-org/repo", mode = "apply" } }
  }

  expect_failures = [var.roles]
}
