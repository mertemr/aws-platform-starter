mock_provider "aws" {
  override_during = plan
}

variables {
  name           = "example-app"
  pull_org_paths = ["o-exampleorg1/r-ab12/ou-ab12-11111111/*"]
}

run "secure_defaults" {
  command = plan

  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE"
    error_message = "Tags must be immutable by default."
  }

  assert {
    condition     = one(aws_ecr_repository.this.image_scanning_configuration).scan_on_push
    error_message = "Scan on push must be on."
  }
}

run "lifecycle_expires_untagged_first" {
  command = plan

  assert {
    condition     = jsondecode(aws_ecr_lifecycle_policy.this.policy).rules[0].selection.tagStatus == "untagged"
    error_message = "Rule 1 expires untagged images."
  }

  assert {
    condition     = jsondecode(aws_ecr_lifecycle_policy.this.policy).rules[1].selection.countNumber == 30
    error_message = "Rule 2 keeps the last 30 images."
  }
}

run "org_can_pull_but_not_push" {
  command = plan

  assert {
    condition     = length(jsondecode(aws_ecr_repository_policy.this[0].policy).Statement) == 1
    error_message = "Only the pull statement without push principals."
  }

  assert {
    condition     = !contains(jsondecode(aws_ecr_repository_policy.this[0].policy).Statement[0].Action, "ecr:PutImage")
    error_message = "Org members must not push."
  }
}

run "no_policy_without_grants" {
  command = plan

  variables {
    pull_org_paths = []
  }

  assert {
    condition     = length(aws_ecr_repository_policy.this) == 0
    error_message = "No repository policy when nothing is granted."
  }
}
