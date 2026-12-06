output "instance_arn" {
  description = "IAM Identity Center instance ARN."
  value       = local.instance_arn
}

output "identity_store_id" {
  description = "Identity Store ID."
  value       = local.identity_store_id
}

output "permission_set_arns" {
  description = "Permission set ARNs keyed by name."
  value       = { for k, ps in aws_ssoadmin_permission_set.this : k => ps.arn }
}

output "group_ids" {
  description = "Group IDs keyed by name (created and external)."
  value       = local.group_ids
}
