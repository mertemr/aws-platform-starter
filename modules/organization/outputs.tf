output "organization_id" {
  description = "Organization ID (o-...)."
  value       = aws_organizations_organization.this.id
}

output "organization_arn" {
  description = "Organization ARN."
  value       = aws_organizations_organization.this.arn
}

output "management_account_id" {
  description = "Management account ID."
  value       = aws_organizations_organization.this.master_account_id
}

output "root_id" {
  description = "Root ID (r-...)."
  value       = local.root_id
}

output "ou_ids" {
  description = "OU IDs keyed by path."
  value       = local.ou_ids
}

output "ou_arns" {
  description = "OU ARNs keyed by path."
  value       = local.ou_arns
}

output "account_ids" {
  description = "Member account IDs keyed by name."
  value       = { for k, a in aws_organizations_account.this : k => a.id }
}
