resource "aws_organizations_organization" "this" {
  feature_set                   = "ALL"
  aws_service_access_principals = var.service_access_principals
  enabled_policy_types          = var.enabled_policy_types
}

locals {
  root_id = aws_organizations_organization.this.roots[0].id

  # Terraform cannot reference a resource from itself, so each OU depth is its own resource.
  ou_depth = { for p in var.organizational_units : p => length(split("/", p)) }
  ou_name  = { for p in var.organizational_units : p => element(split("/", p), length(split("/", p)) - 1) }
  ou_parent = {
    for p in var.organizational_units : p => join("/", slice(split("/", p), 0, length(split("/", p)) - 1))
  }

  ou_ids = merge(
    { for p, ou in aws_organizations_organizational_unit.level1 : p => ou.id },
    { for p, ou in aws_organizations_organizational_unit.level2 : p => ou.id },
    { for p, ou in aws_organizations_organizational_unit.level3 : p => ou.id },
  )
  ou_arns = merge(
    { for p, ou in aws_organizations_organizational_unit.level1 : p => ou.arn },
    { for p, ou in aws_organizations_organizational_unit.level2 : p => ou.arn },
    { for p, ou in aws_organizations_organizational_unit.level3 : p => ou.arn },
  )
}

resource "aws_organizations_organizational_unit" "level1" {
  for_each = { for p, d in local.ou_depth : p => p if d == 1 }

  name      = local.ou_name[each.key]
  parent_id = local.root_id
  tags      = var.tags
}

resource "aws_organizations_organizational_unit" "level2" {
  for_each = { for p, d in local.ou_depth : p => p if d == 2 }

  name      = local.ou_name[each.key]
  parent_id = aws_organizations_organizational_unit.level1[local.ou_parent[each.key]].id
  tags      = var.tags
}

resource "aws_organizations_organizational_unit" "level3" {
  for_each = { for p, d in local.ou_depth : p => p if d == 3 }

  name      = local.ou_name[each.key]
  parent_id = aws_organizations_organizational_unit.level2[local.ou_parent[each.key]].id
  tags      = var.tags
}

resource "aws_organizations_account" "this" {
  for_each = var.accounts

  name              = each.key
  email             = each.value.email
  parent_id         = local.ou_ids[each.value.ou]
  role_name         = var.account_access_role_name
  close_on_deletion = each.value.close_on_deletion
  tags              = merge(var.tags, each.value.tags)

  lifecycle {
    # role_name is only used at creation and is not returned by the API afterwards.
    ignore_changes = [role_name]

    precondition {
      condition     = contains(var.organizational_units, each.value.ou)
      error_message = "Account ${each.key} is placed in OU \"${each.value.ou}\", which is not declared in organizational_units."
    }
  }
}
