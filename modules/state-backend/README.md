# state-backend

S3 bucket for Terraform state: versioned, KMS-encrypted, TLS-only, public access blocked, old versions expire. Locking uses S3 native lock files (`use_lockfile = true`), no DynamoDB table (ADR-0003).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_kms_alias.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_ownership_controls.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| bucket\_name | Name of the S3 bucket that holds Terraform state. | `string` | n/a | yes |
| force\_destroy | Allow destroying the bucket with state inside. Only for throwaway environments. | `bool` | `false` | no |
| kms\_key\_arn | KMS key for state encryption. When null, the module creates a dedicated key. | `string` | `null` | no |
| noncurrent\_version\_expiration\_days | Days to keep old state versions before they expire. | `number` | `90` | no |
| tags | Extra tags for the resources, on top of the provider's default\_tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| backend\_config | Values for an S3 backend block or a -backend-config file. |
| bucket\_arn | State bucket ARN. |
| bucket\_name | State bucket name. |
| kms\_key\_arn | KMS key that encrypts state. |
<!-- END_TF_DOCS -->
