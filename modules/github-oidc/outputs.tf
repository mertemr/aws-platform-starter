output "provider_arn" {
  description = "GitHub OIDC provider ARN."
  value       = local.provider_arn
}

output "role_arns" {
  description = "Role ARNs keyed by role name. Use as role-to-assume in aws-actions/configure-aws-credentials."
  value       = { for k, r in aws_iam_role.this : k => r.arn }
}

output "subjects" {
  description = "Token subjects each role trusts."
  value       = local.subjects
}
