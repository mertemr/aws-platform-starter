mock_provider "aws" {
  override_during = plan
}

variables {
  allowed_regions       = ["us-east-1", "eu-west-1"]
  exempt_principal_arns = ["arn:aws:iam::*:role/landing-zone-deployer"]
  protected_bucket_arns = ["arn:aws:s3:::org-trail-logs"]
  targets = {
    deny-leave-organization = { root = "r-ab12" }
    region-allow-list       = { root = "r-ab12" }
    protect-audit           = { root = "r-ab12" }
    deny-root               = { security = "ou-ab12-11111111", workloads = "ou-ab12-22222222" }
  }
}

run "all_policies_within_size_limit" {
  command = plan

  assert {
    condition     = alltrue([for d in values(local.policies) : length(d) <= 5120])
    error_message = "Every SCP must fit in 5120 characters."
  }

  assert {
    condition     = length(aws_organizations_policy_attachment.this) == 5
    error_message = "Expected one attachment per policy and target."
  }
}

run "region_allow_list_exempts_global_and_deployer" {
  command = plan

  assert {
    condition     = contains(jsondecode(local.policies["region-allow-list"]).Statement[0].NotAction, "iam:*")
    error_message = "IAM must stay usable from any region."
  }

  assert {
    condition     = jsondecode(local.policies["region-allow-list"]).Statement[0].Condition.StringNotEquals["aws:RequestedRegion"] == ["us-east-1", "eu-west-1"]
    error_message = "Region condition must list exactly the allowed regions."
  }

  assert {
    condition     = jsondecode(local.policies["region-allow-list"]).Statement[0].Condition.ArnNotLike["aws:PrincipalARN"] == ["arn:aws:iam::*:role/landing-zone-deployer"]
    error_message = "Deployer must be exempt from the region allow-list."
  }
}

run "protect_audit_covers_bucket" {
  command = plan

  assert {
    condition     = [for st in jsondecode(local.policies["protect-audit"]).Statement : st.Sid] == ["ProtectCloudTrailAndConfig", "ProtectTaggedAuditKeys", "ProtectAuditTag", "ProtectExemptRoles", "ProtectLogArchiveBuckets"]
    error_message = "protect-audit must cover trail/config, tagged keys, exempt roles and the bucket."
  }

  assert {
    condition     = contains(jsondecode(local.policies["protect-audit"]).Statement[0].Action, "cloudtrail:StopLogging")
    error_message = "StopLogging must be denied."
  }
}

run "exempt_roles_cannot_be_hijacked" {
  command = plan

  assert {
    condition     = jsondecode(local.policies["protect-audit"]).Statement[3].Resource == ["arn:aws:iam::*:role/landing-zone-deployer"]
    error_message = "Only exempt principals may change the exempt roles."
  }

  assert {
    condition     = contains(jsondecode(local.policies["protect-audit"]).Statement[3].Action, "iam:UpdateAssumeRolePolicy")
    error_message = "Trust policy changes on exempt roles must be denied."
  }
}

run "kms_is_not_a_global_service" {
  command = plan

  assert {
    condition     = !contains(jsondecode(local.policies["region-allow-list"]).Statement[0].NotAction, "kms:*")
    error_message = "KMS is regional and must be bound by the region allow-list."
  }
}

run "rejects_wildcard_role_name" {
  command = plan

  variables {
    exempt_principal_arns = ["arn:aws:iam::*:role/*"]
  }

  expect_failures = [var.exempt_principal_arns]
}

run "partial_adoption" {
  command = plan

  variables {
    enabled = ["deny-leave-organization"]
  }

  assert {
    condition     = keys(aws_organizations_policy.this) == ["deny-leave-organization"]
    error_message = "Only enabled policies are created."
  }

  assert {
    condition     = length(aws_organizations_policy_attachment.this) == 1
    error_message = "Attachments for disabled policies must be skipped."
  }
}

run "no_exemptions_means_no_condition" {
  command = plan

  variables {
    exempt_principal_arns = []
  }

  assert {
    condition     = !can(jsondecode(local.policies["protect-audit"]).Statement[0].Condition) && length(jsondecode(local.policies["protect-audit"]).Statement) == 4
    error_message = "No Condition key at all without exempt principals."
  }
}

run "rejects_empty_region_list" {
  command = plan

  variables {
    allowed_regions = []
  }

  expect_failures = [var.allowed_regions]
}

run "rejects_unknown_policy" {
  command = plan

  variables {
    enabled = ["deny-everything"]
  }

  expect_failures = [var.enabled]
}

run "rejects_bad_target" {
  command = plan

  variables {
    targets = { deny-root = { bad = "not-an-id" } }
  }

  expect_failures = [var.targets]
}
