terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {}
}

# Management account: the organization trail.
provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]

  skip_metadata_api_check = local.is_local
  s3_use_path_style       = local.is_local

  dynamic "endpoints" {
    for_each = local.is_local ? [var.aws_endpoint] : []
    content {
      cloudtrail    = endpoints.value
      iam           = endpoints.value
      organizations = endpoints.value
      sts           = endpoints.value
    }
  }

  default_tags {
    tags = local.default_tags
  }
}

# Log-archive account: the bucket and key that receive the trail.
provider "aws" {
  alias               = "log_archive"
  region              = var.region
  allowed_account_ids = [var.account_ids["log-archive"]]

  assume_role {
    role_arn     = "arn:aws:iam::${var.account_ids["log-archive"]}:role/${var.member_role_name}"
    session_name = "landing-zone-log-archive"
  }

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
