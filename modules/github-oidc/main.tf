locals {
  issuer = "token.actions.githubusercontent.com"

  provider_arn = var.create_provider ? aws_iam_openid_connect_provider.github[0].arn : var.provider_arn

  # With immutable subjects GitHub writes repo:<owner>@<owner id>/<name>@<repository id>. A role
  # trusts one form only, so a repository that later takes over the name gets nothing.
  subject_prefix = {
    for name, r in var.roles : name => r.repository_ids == null ? "repo:${r.repository}" : format(
      "repo:%s@%s/%s@%s",
      split("/", r.repository)[0], r.repository_ids.owner,
      split("/", r.repository)[1], r.repository_ids.repository,
    )
  }

  subjects = {
    for name, r in var.roles : name => r.mode == "plan"
    ? ["${local.subject_prefix[name]}:pull_request"]
    : [for e in r.environments : "${local.subject_prefix[name]}:environment:${e}"]
  }

  trust = {
    for name, r in var.roles : name => jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Sid       = "GitHubActions"
        Effect    = "Allow"
        Principal = { Federated = local.provider_arn }
        Action    = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${local.issuer}:aud" = "sts.amazonaws.com"
            "${local.issuer}:sub" = local.subjects[name]
          }
        }
      }]
    })
  }

  # Access is limited to the state keys under state_key_prefixes. Plan roles may create and
  # remove lock files there but never write state.
  state_policy = {
    for name, r in var.roles : name => jsonencode({
      Version = "2012-10-17"
      Statement = concat(
        [{
          Sid       = "ListState"
          Effect    = "Allow"
          Action    = ["s3:ListBucket"]
          Resource  = r.state_bucket_arn
          Condition = { StringLike = { "s3:prefix" = [for p in r.state_key_prefixes : "${p}*"] } }
        }],
        [{
          Sid      = r.mode == "plan" ? "ReadState" : "ReadWriteState"
          Effect   = "Allow"
          Action   = r.mode == "plan" ? ["s3:GetObject"] : ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
          Resource = [for p in r.state_key_prefixes : "${r.state_bucket_arn}/${p}*"]
        }],
        r.mode == "plan" ? [{
          Sid      = "LockState"
          Effect   = "Allow"
          Action   = ["s3:PutObject", "s3:DeleteObject"]
          Resource = [for p in r.state_key_prefixes : "${r.state_bucket_arn}/${p}*.tflock"]
        }] : [],
      )
    }) if r.state_bucket_arn != null
  }

  policy_attachments = merge([
    for name, r in var.roles : {
      for arn in(r.mode == "plan" ? ["arn:aws:iam::aws:policy/ReadOnlyAccess"] : r.policy_arns) :
      "${name}/${arn}" => { role = name, policy_arn = arn }
    }
  ]...)
}

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_provider ? 1 : 0

  url            = "https://${local.issuer}"
  client_id_list = ["sts.amazonaws.com"]
  tags           = var.tags
}

resource "aws_iam_role" "this" {
  for_each = var.roles

  name                 = each.key
  description          = "GitHub Actions ${each.value.mode} role for ${each.value.repository}"
  assume_role_policy   = local.trust[each.key]
  max_session_duration = each.value.max_session_duration
  tags                 = merge(var.tags, { Repository = each.value.repository, Mode = each.value.mode })

  lifecycle {
    precondition {
      condition     = local.provider_arn != null
      error_message = "Set provider_arn when create_provider is false."
    }
  }
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = local.policy_attachments

  role       = aws_iam_role.this[each.value.role].name
  policy_arn = each.value.policy_arn
}

resource "aws_iam_role_policy" "state" {
  for_each = local.state_policy

  name   = "terraform-state"
  role   = aws_iam_role.this[each.key].id
  policy = each.value
}

# ReadOnlyAccess would let anyone who can open a pull request read secret values. Terraform in
# this repository never reads them: secrets live in Secrets Manager and their values are set
# outside Terraform, so plan roles lose nothing. (SSM Parameter Store is for configuration
# only; ReadOnlyAccess can decrypt SecureString parameters.)
resource "aws_iam_role_policy" "deny_secret_values" {
  for_each = { for k, r in var.roles : k => r if r.mode == "plan" }

  name = "deny-secret-values"
  role = aws_iam_role.this[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "NoSecretValues"
      Effect   = "Deny"
      Action   = ["secretsmanager:BatchGetSecretValue", "secretsmanager:GetSecretValue"]
      Resource = "*"
    }]
  })
}

resource "aws_iam_role_policy" "inline" {
  for_each = { for k, r in var.roles : k => r if r.inline_policy != null }

  name   = "inline"
  role   = aws_iam_role.this[each.key].id
  policy = each.value.inline_policy
}
