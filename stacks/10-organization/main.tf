locals {
  is_local     = var.aws_endpoint != null
  default_tags = merge(var.tags, { Stack = "10-organization" })

  accounts = {
    log-archive     = { ou = "Security" }
    shared-services = { ou = "Infrastructure" }
    workload-dev    = { ou = "Workloads/Dev" }
    workload-prod   = { ou = "Workloads/Prod" }
  }

  account_ids = module.organization.account_ids
}

module "organization" {
  source = "../../modules/organization"

  organizational_units = ["Security", "Infrastructure", "Workloads", "Workloads/Dev", "Workloads/Prod"]

  accounts = {
    for name, a in local.accounts : name => {
      email             = "aws+${name}@${var.account_email_domain}"
      ou                = a.ou
      close_on_deletion = var.close_accounts_on_deletion
    }
  }
}

module "guardrails" {
  source = "../../modules/scp-baseline"

  name_prefix           = "${var.name_prefix}-baseline"
  allowed_regions       = var.allowed_regions
  exempt_principal_arns = var.scp_exempt_principal_arns
  # Same name 11-log-archive gives the bucket.
  protected_bucket_arns = ["arn:aws:s3:::${var.name_prefix}-org-trail-${local.account_ids["log-archive"]}"]

  targets = {
    deny-leave-organization = { root = module.organization.root_id }
    region-allow-list       = { root = module.organization.root_id }
    protect-audit           = { root = module.organization.root_id }
    # Member-account root users have no job once accounts are vended. Management is never
    # bound by SCPs, so attaching at the root would only add noise.
    deny-root = {
      security       = module.organization.ou_ids["Security"]
      infrastructure = module.organization.ou_ids["Infrastructure"]
      workloads      = module.organization.ou_ids["Workloads"]
    }
  }
}

module "identity_center" {
  source = "../../modules/identity-center"

  permission_sets = {
    PlatformAdmin = {
      description         = "Full administration, short sessions"
      session_duration    = "PT2H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
    Developer = {
      description         = "Build and operate workloads, no IAM changes"
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]
    }
    ReadOnly = {
      description         = "Read-only across services"
      managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    }
    Billing = {
      description         = "Cost and billing"
      managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/Billing"]
    }
  }

  groups = {
    platform-admins = { description = "Platform engineering" }
    developers      = { description = "Application developers" }
    auditors        = { description = "Security and compliance, read only" }
    finance         = { description = "Cost owners" }
  }

  assignments = merge(
    { for name in keys(local.accounts) : "platform-admins/${name}" => { group = "platform-admins", permission_set = "PlatformAdmin", account_id = local.account_ids[name] } },
    { for name in keys(local.accounts) : "auditors/${name}" => { group = "auditors", permission_set = "ReadOnly", account_id = local.account_ids[name] } },
    {
      "developers/workload-dev"  = { group = "developers", permission_set = "Developer", account_id = local.account_ids["workload-dev"] }
      "developers/workload-prod" = { group = "developers", permission_set = "ReadOnly", account_id = local.account_ids["workload-prod"] }
      "finance/management"       = { group = "finance", permission_set = "Billing", account_id = var.account_id }
    },
  )
}
