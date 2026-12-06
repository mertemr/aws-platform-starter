mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
}

mock_provider "aws" {
  alias           = "log_archive"
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = { account_id = "222222222222" }
  }
}

variables {
  bucket_name     = "org-trail-logs"
  organization_id = "o-exampleorg1"
}

run "trail_is_org_wide_and_validated" {
  command = plan

  assert {
    condition     = aws_cloudtrail.organization.is_organization_trail && aws_cloudtrail.organization.is_multi_region_trail && aws_cloudtrail.organization.enable_log_file_validation
    error_message = "Trail must be organization-wide, multi-region and validated."
  }

  assert {
    condition     = local.trail_arn == "arn:aws:cloudtrail:us-east-1:111111111111:trail/organization-trail"
    error_message = "Trail ARN must be built from the management account."
  }
}

run "bucket_is_locked_in_compliance_by_default" {
  command = plan

  assert {
    condition     = aws_s3_bucket.logs.object_lock_enabled
    error_message = "Object Lock must be enabled at bucket creation."
  }

  assert {
    condition     = one(one(aws_s3_bucket_object_lock_configuration.logs.rule).default_retention).mode == "COMPLIANCE"
    error_message = "Default mode must be COMPLIANCE."
  }
}

run "bucket_policy_pins_trail_and_paths" {
  command = plan

  assert {
    condition     = local.bucket_policy.Statement[0].Sid == "DenyInsecureTransport"
    error_message = "TLS must be enforced by default."
  }

  assert {
    condition     = local.bucket_policy.Statement[2].Condition.StringEquals["aws:SourceArn"] == local.trail_arn
    error_message = "Only this trail may write."
  }

  assert {
    condition     = contains(local.bucket_policy.Statement[2].Resource, "arn:aws:s3:::org-trail-logs/AWSLogs/o-exampleorg1/*")
    error_message = "Member-account logs land under the organization ID path."
  }
}

run "kms_key_admin_is_log_archive" {
  command = plan

  assert {
    condition     = jsondecode(aws_kms_key.trail.policy).Statement[0].Principal.AWS == "arn:aws:iam::222222222222:root"
    error_message = "The key must be administered by the log-archive account, not management."
  }
}

run "rejects_force_destroy_with_compliance" {
  command = plan

  variables {
    force_destroy = true
  }

  expect_failures = [aws_s3_bucket.logs]
}

run "rejects_expiry_before_retention" {
  command = plan

  variables {
    retention_days  = 400
    expiration_days = 365
  }

  expect_failures = [var.expiration_days]
}

run "throwaway_mode" {
  command = plan

  variables {
    object_lock_mode = "GOVERNANCE"
    retention_days   = 1
    expiration_days  = 1
    force_destroy    = true
    enforce_tls      = false
  }

  assert {
    condition     = length(local.bucket_policy.Statement) == 2
    error_message = "Without TLS enforcement only the CloudTrail statements remain."
  }
}
