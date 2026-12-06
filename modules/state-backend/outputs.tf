output "bucket_name" {
  description = "State bucket name."
  value       = aws_s3_bucket.state.id
}

output "bucket_arn" {
  description = "State bucket ARN."
  value       = aws_s3_bucket.state.arn
}

output "kms_key_arn" {
  description = "KMS key that encrypts state."
  value       = local.kms_key_arn
}

output "backend_config" {
  description = "Values for an S3 backend block or a -backend-config file."
  value = {
    bucket       = aws_s3_bucket.state.id
    region       = data.aws_region.current.region
    encrypt      = true
    use_lockfile = true
    kms_key_id   = local.kms_key_arn
  }
}
