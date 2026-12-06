# The trail lives in the management account (default provider). The bucket and its KMS key
# live in the log-archive account (aws.log_archive), so nobody who can touch workloads or the
# trail can also delete the evidence.

data "aws_caller_identity" "management" {}
data "aws_caller_identity" "log_archive" {
  provider = aws.log_archive
}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  partition     = data.aws_partition.current.partition
  region        = data.aws_region.current.region
  management_id = data.aws_caller_identity.management.account_id
  archive_id    = data.aws_caller_identity.log_archive.account_id

  # Known before the trail exists, so the bucket and key policies can pin it without a cycle.
  trail_arn  = "arn:${local.partition}:cloudtrail:${local.region}:${local.management_id}:trail/${var.trail_name}"
  bucket_arn = "arn:${local.partition}:s3:::${var.bucket_name}"
}

# --- KMS key (log-archive) ---------------------------------------------------------

resource "aws_kms_key" "trail" {
  provider = aws.log_archive

  description             = "Organization CloudTrail logs"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  # The protect-audit SCP denies disabling, deleting or re-keying keys with this tag.
  tags = merge(var.tags, { (var.protection_tag.key) = var.protection_tag.value })

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:${local.partition}:iam::${local.archive_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "CloudTrailEncrypt"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = ["kms:GenerateDataKey*"]
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceArn" = local.trail_arn }
          StringLike   = { "kms:EncryptionContext:aws:cloudtrail:arn" = "arn:${local.partition}:cloudtrail:*:${local.management_id}:trail/*" }
        }
      },
      {
        Sid       = "CloudTrailDescribe"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:DescribeKey"
        Resource  = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "trail" {
  provider = aws.log_archive

  name          = "alias/${var.trail_name}"
  target_key_id = aws_kms_key.trail.key_id
}

# --- Bucket (log-archive) ----------------------------------------------------------

resource "aws_s3_bucket" "logs" {
  provider = aws.log_archive

  bucket              = var.bucket_name
  object_lock_enabled = true
  force_destroy       = var.force_destroy
  tags                = var.tags

  lifecycle {
    precondition {
      condition     = !(var.force_destroy && var.object_lock_mode == "COMPLIANCE")
      error_message = "force_destroy cannot work with COMPLIANCE retention; use GOVERNANCE for throwaway environments."
    }
  }
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  provider = aws.log_archive

  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.logs]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.trail.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "archive-then-expire"
    status = "Enabled"
    filter {}

    transition {
      days          = var.transition_to_glacier_days
      storage_class = "GLACIER"
    }

    expiration {
      days = var.expiration_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.expiration_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.logs]
}

locals {
  bucket_policy = {
    Version = "2012-10-17"
    Statement = concat(
      var.enforce_tls ? [{
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [local.bucket_arn, "${local.bucket_arn}/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      }] : [],
      [
        {
          Sid       = "CloudTrailAclCheck"
          Effect    = "Allow"
          Principal = { Service = "cloudtrail.amazonaws.com" }
          Action    = "s3:GetBucketAcl"
          Resource  = local.bucket_arn
          Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
        },
        {
          Sid       = "CloudTrailWrite"
          Effect    = "Allow"
          Principal = { Service = "cloudtrail.amazonaws.com" }
          Action    = "s3:PutObject"
          Resource = [
            "${local.bucket_arn}/AWSLogs/${local.management_id}/*",
            "${local.bucket_arn}/AWSLogs/${var.organization_id}/*",
          ]
          Condition = {
            StringEquals = {
              "aws:SourceArn" = local.trail_arn
              "s3:x-amz-acl"  = "bucket-owner-full-control"
            }
          }
        },
      ],
    )
  }
}

resource "aws_s3_bucket_policy" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  policy = jsonencode(local.bucket_policy)

  depends_on = [aws_s3_bucket_public_access_block.logs]
}

# --- Trail (management) -------------------------------------------------------------

resource "aws_cloudtrail" "organization" {
  name                          = var.trail_name
  s3_bucket_name                = aws_s3_bucket.logs.id
  kms_key_id                    = aws_kms_key.trail.arn
  is_organization_trail         = true
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  tags                          = var.tags

  depends_on = [
    aws_s3_bucket_policy.logs,
    aws_s3_bucket_object_lock_configuration.logs,
    aws_s3_bucket_server_side_encryption_configuration.logs,
  ]
}
