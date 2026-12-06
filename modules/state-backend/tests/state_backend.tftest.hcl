mock_provider "aws" {
  override_during = plan

  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:111111111111:key/created" }
  }
}

variables {
  bucket_name = "aps-tfstate-111111111111"
}

run "creates_key_when_none_given" {
  command = plan

  assert {
    condition     = length(aws_kms_key.state) == 1 && aws_kms_key.state[0].enable_key_rotation
    error_message = "A rotating KMS key must be created by default."
  }

  assert {
    condition     = output.backend_config.use_lockfile && output.backend_config.kms_key_id == "arn:aws:kms:us-east-1:111111111111:key/created"
    error_message = "Backend config must use native locking and the created key."
  }
}

run "uses_given_key" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:111111111111:key/shared"
  }

  assert {
    condition     = length(aws_kms_key.state) == 0
    error_message = "No key is created when one is passed in."
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.state.rule).apply_server_side_encryption_by_default).kms_master_key_id == "arn:aws:kms:us-east-1:111111111111:key/shared"
    error_message = "Bucket must be encrypted with the given key."
  }
}

run "bucket_is_private_and_versioned" {
  command = plan

  assert {
    condition     = aws_s3_bucket_public_access_block.state.restrict_public_buckets && aws_s3_bucket_public_access_block.state.block_public_policy
    error_message = "Public access must be blocked."
  }

  assert {
    condition     = one(aws_s3_bucket_versioning.state.versioning_configuration).status == "Enabled"
    error_message = "Versioning must be on."
  }

  assert {
    condition     = !aws_s3_bucket.state.force_destroy
    error_message = "force_destroy must be off by default."
  }
}

run "rejects_invalid_bucket_name" {
  command = plan

  variables {
    bucket_name = "Bad_Bucket"
  }

  expect_failures = [var.bucket_name]
}
