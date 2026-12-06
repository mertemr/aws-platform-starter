locals {
  # Written as HCL objects, not aws_iam_policy_document, so they can be asserted in plain
  # `terraform test` runs with a mocked provider.
  exempt_condition = length(var.exempt_principal_arns) == 0 ? {} : {
    ArnNotLike = { "aws:PrincipalARN" = var.exempt_principal_arns }
  }
  # An empty Condition block is invalid in IAM, so the key is left out instead.
  exempt_statement_condition = length(var.exempt_principal_arns) == 0 ? {} : { Condition = local.exempt_condition }

  documents = {
    deny-leave-organization = {
      Version = "2012-10-17"
      Statement = [{
        Sid      = "DenyLeaveOrganization"
        Effect   = "Deny"
        Action   = ["organizations:LeaveOrganization"]
        Resource = "*"
      }]
    }

    region-allow-list = {
      Version = "2012-10-17"
      Statement = [{
        Sid       = "DenyOutsideAllowedRegions"
        Effect    = "Deny"
        NotAction = var.global_service_actions
        Resource  = "*"
        Condition = merge(
          { StringNotEquals = { "aws:RequestedRegion" = var.allowed_regions } },
          local.exempt_condition,
        )
      }]
    }

    protect-audit = {
      Version = "2012-10-17"
      Statement = concat(
        [merge({
          Sid    = "ProtectCloudTrailAndConfig"
          Effect = "Deny"
          Action = [
            "cloudtrail:DeleteTrail",
            "cloudtrail:PutEventSelectors",
            "cloudtrail:StopLogging",
            "cloudtrail:UpdateTrail",
            "config:DeleteConfigRule",
            "config:DeleteConfigurationRecorder",
            "config:DeleteDeliveryChannel",
            "config:StopConfigurationRecorder",
          ]
          Resource = "*"
        }, local.exempt_statement_condition)],
        [{
          Sid    = "ProtectTaggedAuditKeys"
          Effect = "Deny"
          Action = [
            "kms:CreateGrant",
            "kms:DeleteAlias",
            "kms:DisableKey",
            "kms:DisableKeyRotation",
            "kms:PutKeyPolicy",
            "kms:ScheduleKeyDeletion",
            "kms:TagResource",
            "kms:UntagResource",
            "kms:UpdateAlias",
          ]
          Resource  = "*"
          Condition = merge({ StringEquals = { "aws:ResourceTag/${var.protection_tag.key}" = var.protection_tag.value } }, local.exempt_condition)
        }],
        [{
          # Without this, anyone could tag their own key as "audit" or move the tag around.
          Sid       = "ProtectAuditTag"
          Effect    = "Deny"
          Action    = ["kms:TagResource", "kms:UntagResource"]
          Resource  = "*"
          Condition = merge({ "ForAnyValue:StringEquals" = { "aws:TagKeys" = [var.protection_tag.key] } }, local.exempt_condition)
        }],
        length(var.exempt_principal_arns) == 0 ? [] : [merge({
          Sid    = "ProtectExemptRoles"
          Effect = "Deny"
          Action = [
            "iam:AttachRolePolicy",
            "iam:CreateRole",
            "iam:DeleteRole",
            "iam:DeleteRolePermissionsBoundary",
            "iam:DeleteRolePolicy",
            "iam:DetachRolePolicy",
            "iam:PutRolePermissionsBoundary",
            "iam:PutRolePolicy",
            "iam:UpdateAssumeRolePolicy",
            "iam:UpdateRole",
          ]
          Resource = var.exempt_principal_arns
        }, local.exempt_statement_condition)],
        length(var.protected_bucket_arns) == 0 ? [] : [merge({
          Sid    = "ProtectLogArchiveBuckets"
          Effect = "Deny"
          Action = [
            "s3:DeleteBucket",
            "s3:DeleteBucketPolicy",
            "s3:PutBucketObjectLockConfiguration",
            "s3:PutBucketPolicy",
            "s3:PutBucketVersioning",
            "s3:PutEncryptionConfiguration",
            "s3:PutLifecycleConfiguration",
          ]
          Resource = var.protected_bucket_arns
        }, local.exempt_statement_condition)],
      )
    }

    deny-root = {
      Version = "2012-10-17"
      Statement = [{
        Sid       = "DenyRootUser"
        Effect    = "Deny"
        Action    = "*"
        Resource  = "*"
        Condition = { ArnLike = { "aws:PrincipalArn" = ["arn:aws:iam::*:root"] } }
      }]
    }
  }

  policies = { for name in var.enabled : name => jsonencode(local.documents[name]) }

  attachments = merge([
    for name, ids in var.targets : { for label, id in ids : "${name}/${label}" => { policy = name, target = id } }
    if contains(var.enabled, name)
  ]...)
}

resource "aws_organizations_policy" "this" {
  for_each = local.policies

  name        = "${var.name_prefix}-${each.key}"
  description = "Baseline guardrail: ${each.key}"
  type        = "SERVICE_CONTROL_POLICY"
  content     = each.value
  tags        = var.tags

  lifecycle {
    precondition {
      # SCP size limit. jsonencode output has no insignificant whitespace.
      condition     = length(each.value) <= 5120
      error_message = "SCP ${each.key} is ${length(each.value)} characters; the limit is 5120."
    }
  }
}

resource "aws_organizations_policy_attachment" "this" {
  for_each = local.attachments

  policy_id = aws_organizations_policy.this[each.value.policy].id
  target_id = each.value.target
}
