output "kms_key_arn" {
  description = "KMS key encrypting the secrets; pass it to ecs-service as secrets_kms_key_arns."
  value       = aws_kms_key.secrets.arn
}

output "secret_arns" {
  description = "Secret ARNs keyed by \"<service>/<name>\"."
  value       = { for k, s in aws_secretsmanager_secret.this : k => s.arn }
}
