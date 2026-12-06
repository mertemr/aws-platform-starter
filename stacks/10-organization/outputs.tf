output "organization_id" {
  description = "Organization ID."
  value       = module.organization.organization_id
}

output "root_id" {
  description = "Organization root ID."
  value       = module.organization.root_id
}

output "ou_ids" {
  description = "OU IDs keyed by path."
  value       = module.organization.ou_ids
}

output "account_ids" {
  description = "All account IDs keyed by name, management included. scripts/tf.sh reads this."
  value       = merge(module.organization.account_ids, { management = module.organization.management_account_id })
}

output "scp_ids" {
  description = "Guardrail SCP IDs."
  value       = module.guardrails.policy_ids
}

output "permission_set_arns" {
  description = "Identity Center permission sets."
  value       = module.identity_center.permission_set_arns
}

output "organization" {
  description = "IDs later stacks need (scripts/export-org.sh writes them to .build/)."
  value = {
    id      = module.organization.organization_id
    root_id = module.organization.root_id
    ou_ids  = module.organization.ou_ids
  }
}
