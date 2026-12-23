terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Partial configuration: scripts/tf.sh writes bucket, key and credentials.
  # The very first apply runs with a local backend override, then migrates into the
  # bucket it just created (make bootstrap).
  backend "s3" {}
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]

  # Local (Floci) only: every service this stack uses points at the emulator.
  skip_metadata_api_check = local.is_local
  s3_use_path_style       = local.is_local

  dynamic "endpoints" {
    for_each = local.is_local ? [var.aws_endpoint] : []
    content {
      iam       = endpoints.value
      kms       = endpoints.value
      s3        = endpoints.value
      s3control = endpoints.value # the provider reads bucket tags through it
      sts       = endpoints.value
    }
  }

  default_tags {
    tags = local.default_tags
  }
}
