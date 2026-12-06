mock_provider "aws" {
  override_during = plan

  mock_data "aws_ssoadmin_instances" {
    defaults = {
      arns               = ["arn:aws:sso:::instance/ssoins-1111111111111111"]
      identity_store_ids = ["d-1111111111"]
    }
  }
}

variables {
  permission_sets = {
    ReadOnly  = { description = "Read only", managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"] }
    Developer = { description = "Power user", session_duration = "PT8H", managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"], inline_policy = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  groups = { platform = {}, developers = {} }
  assignments = {
    "platform/dev"   = { group = "platform", permission_set = "ReadOnly", account_id = "111111111111" }
    "developers/dev" = { group = "developers", permission_set = "Developer", account_id = "111111111111" }
  }
}

run "creates_sets_policies_and_assignments" {
  command = plan

  assert {
    condition     = length(aws_ssoadmin_permission_set.this) == 2 && length(aws_ssoadmin_managed_policy_attachment.this) == 2
    error_message = "Expected two permission sets with one managed policy each."
  }

  assert {
    condition     = keys(aws_ssoadmin_permission_set_inline_policy.this) == ["Developer"]
    error_message = "Only Developer has an inline policy."
  }

  assert {
    condition     = aws_ssoadmin_permission_set.this["ReadOnly"].session_duration == "PT4H"
    error_message = "Default session is four hours."
  }

  assert {
    condition     = length(aws_ssoadmin_account_assignment.this) == 2
    error_message = "Expected two assignments."
  }
}

run "external_groups_can_be_assigned" {
  command = plan

  variables {
    groups             = {}
    external_group_ids = { platform = "906700aaaa-11111111-2222-3333-4444-555555555555", developers = "906700aaaa-11111111-2222-3333-4444-666666666666" }
  }

  assert {
    condition     = aws_ssoadmin_account_assignment.this["platform/dev"].principal_id == "906700aaaa-11111111-2222-3333-4444-555555555555"
    error_message = "External group IDs must be used as principals."
  }
}

run "rejects_unknown_permission_set" {
  command = plan

  variables {
    assignments = { "platform/dev" = { group = "platform", permission_set = "Admin", account_id = "111111111111" } }
  }

  expect_failures = [aws_ssoadmin_account_assignment.this["platform/dev"]]
}

run "rejects_long_session" {
  command = plan

  variables {
    permission_sets = { Admin = { description = "x", session_duration = "PT24H", managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"] } }
    assignments     = {}
  }

  expect_failures = [var.permission_sets]
}

run "rejects_policyless_set" {
  command = plan

  variables {
    permission_sets = { Empty = { description = "x" } }
    assignments     = {}
  }

  expect_failures = [var.permission_sets]
}
