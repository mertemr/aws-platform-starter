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

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]

  skip_metadata_api_check = local.is_local
  s3_use_path_style       = local.is_local

  dynamic "endpoints" {
    for_each = local.is_local ? [var.aws_endpoint] : []
    content {
      iam           = endpoints.value
      identitystore = endpoints.value
      organizations = endpoints.value
      ssoadmin      = endpoints.value
      sts           = endpoints.value
    }
  }

  default_tags {
    tags = local.default_tags
  }
}
