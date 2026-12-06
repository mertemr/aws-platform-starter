output "policy_ids" {
  description = "SCP IDs keyed by policy name."
  value       = { for k, p in aws_organizations_policy.this : k => p.id }
}

output "documents" {
  description = "Rendered policy documents keyed by policy name."
  value       = local.policies
}
