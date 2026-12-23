# Baseline every member account gets when it is vended: its own state bucket, the GitHub OIDC
# roles its pipelines use, and a budget. Run by the landing zone, so its state stays in the
# management account.

locals {
  is_local     = var.aws_endpoint != null
  default_tags = merge(var.tags, { Stack = "20-account-baseline", Account = var.account_name })

  # Built from the name, not read from the module, so it is known at plan time: the OIDC
  # module decides which roles get a state policy from it.
  state_bucket     = "${var.name_prefix}-tfstate-${var.account_id}"
  state_bucket_arn = "arn:aws:s3:::${local.state_bucket}"

  push_only = length(var.ecr_push_repositories) > 0
  ecr_push_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "Login"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "PushImages"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = [for r in var.ecr_push_repositories : "arn:aws:ecr:${var.region}:${var.account_id}:repository/${r}"]
      },
    ]
  })
}

module "state" {
  source = "../../modules/state-backend"

  bucket_name   = local.state_bucket
  force_destroy = var.force_destroy_state
}

module "github" {
  source = "../../modules/github-oidc"

  roles = merge(
    var.create_plan_role ? {
      "${var.name_prefix}-gh-plan" = {
        repository       = var.github_repository
        repository_ids   = var.github_repository_ids
        mode             = "plan"
        state_bucket_arn = local.state_bucket_arn
      }
    } : {},
    {
      for env in var.deploy_environments : "${var.name_prefix}-gh-apply-${env}" => {
        repository     = var.github_repository
        repository_ids = var.github_repository_ids
        mode           = "apply"
        environments   = [env]
        policy_arns    = local.push_only ? [] : var.apply_policy_arns
        inline_policy  = local.push_only ? local.ecr_push_policy : null
        # A push-only role does not run Terraform.
        state_bucket_arn = local.push_only ? null : local.state_bucket_arn
      }
    },
  )
}

module "budgets" {
  source = "../../modules/budgets"

  account_id          = var.account_id
  name_prefix         = "${var.name_prefix}-${var.account_name}"
  monthly_limit_usd   = var.monthly_budget_usd
  notification_emails = var.budget_emails
  tag_budgets = {
    for service, limit in var.service_budgets : service => {
      tag_key   = "Service"
      tag_value = service
      limit_usd = limit
    }
  }
}

output "state_bucket" {
  description = "This account's state bucket."
  value       = module.state.bucket_name
}

output "github_role_arns" {
  description = "Roles for aws-actions/configure-aws-credentials."
  value       = module.github.role_arns
}
