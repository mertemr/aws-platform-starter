# org-trail

Organization CloudTrail in the management account, delivering to a KMS-encrypted, Object Lock bucket in the log-archive account. Needs two providers: `aws` (management) and `aws.log_archive`. See ADR-0008.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudtrail.organization](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudtrail) | resource |
| [aws_kms_alias.trail](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.trail](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_object_lock_configuration.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_object_lock_configuration) | resource |
| [aws_s3_bucket_ownership_controls.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| bucket\_name | Log-archive bucket name (created in the log-archive account). | `string` | n/a | yes |
| organization\_id | Organization ID, for the bucket policy path of member-account logs. | `string` | n/a | yes |
| enforce\_tls | Deny non-TLS requests in the bucket policy. | `bool` | `true` | no |
| expiration\_days | Delete log objects after this many days. Must not be shorter than retention. | `number` | `730` | no |
| force\_destroy | Let Terraform empty the bucket on destroy (GOVERNANCE mode only). For throwaway environments. | `bool` | `false` | no |
| object\_lock\_mode | COMPLIANCE: nobody can delete logs before retention ends, root included. GOVERNANCE: privileged principals can bypass (throwaway environments only). | `string` | `"COMPLIANCE"` | no |
| protection\_tag | Tag that the protect-audit SCP uses to find audit KMS keys. | ```object({ key = string value = string })``` | ```{ "key": "aps:protection", "value": "audit" }``` | no |
| retention\_days | Object Lock default retention. | `number` | `365` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |
| trail\_name | Name of the organization trail. | `string` | `"organization-trail"` | no |
| transition\_to\_glacier\_days | Move log objects to Glacier Flexible Retrieval after this many days. | `number` | `90` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| bucket\_arn | Log-archive bucket ARN. |
| bucket\_name | Log-archive bucket name. |
| kms\_key\_arn | KMS key that encrypts the logs. |
| trail\_arn | Organization trail ARN. |
<!-- END_TF_DOCS -->
