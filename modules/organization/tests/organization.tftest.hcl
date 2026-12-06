mock_provider "aws" {
  override_during = plan

  mock_resource "aws_organizations_organization" {
    defaults = {
      id                = "o-exampleorg1"
      master_account_id = "000000000000"
      roots             = [{ id = "r-ab12", arn = "arn:aws:organizations::000000000000:root/o-exampleorg1/r-ab12", name = "Root", policy_types = [] }]
    }
  }
}

variables {
  organizational_units = ["Security", "Workloads", "Workloads/Dev", "Workloads/Prod", "Workloads/Prod/Regulated"]
  accounts = {
    log-archive   = { email = "log-archive@example.com", ou = "Security" }
    workload-prod = { email = "prod@example.com", ou = "Workloads/Prod" }
  }
}

run "builds_ou_tree_by_depth" {
  command = plan

  assert {
    condition     = length(aws_organizations_organizational_unit.level1) == 2
    error_message = "Expected two top-level OUs."
  }

  assert {
    condition     = length(aws_organizations_organizational_unit.level2) == 2 && length(aws_organizations_organizational_unit.level3) == 1
    error_message = "Expected two second-level OUs and one third-level OU."
  }

  assert {
    condition     = aws_organizations_organizational_unit.level3["Workloads/Prod/Regulated"].name == "Regulated"
    error_message = "OU name must be the last path segment."
  }

  assert {
    condition     = aws_organizations_organizational_unit.level1["Security"].parent_id == "r-ab12"
    error_message = "Top-level OUs must hang off the root."
  }
}

run "accounts_keep_access_role" {
  command = plan

  assert {
    condition     = aws_organizations_account.this["log-archive"].role_name == "OrganizationAccountAccessRole"
    error_message = "Accounts must be created with the access role."
  }

  assert {
    condition     = aws_organizations_account.this["workload-prod"].close_on_deletion == false
    error_message = "Accounts must not close on deletion by default."
  }
}

run "rejects_orphan_ou" {
  command = plan

  variables {
    organizational_units = ["Workloads/Dev"]
    accounts             = {}
  }

  expect_failures = [var.organizational_units]
}

run "rejects_too_deep_ou" {
  command = plan

  variables {
    organizational_units = ["A", "A/B", "A/B/C", "A/B/C/D"]
    accounts             = {}
  }

  expect_failures = [var.organizational_units]
}

run "rejects_account_in_unknown_ou" {
  command = plan

  variables {
    accounts = { stray = { email = "stray@example.com", ou = "Sandbox" } }
  }

  expect_failures = [aws_organizations_account.this["stray"]]
}

run "rejects_duplicate_email" {
  command = plan

  variables {
    accounts = {
      one = { email = "same@example.com", ou = "Security" }
      two = { email = "SAME@example.com", ou = "Security" }
    }
  }

  expect_failures = [var.accounts]
}
