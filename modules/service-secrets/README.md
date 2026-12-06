# service-secrets

Secrets Manager secrets (`<service>/<env>/<name>`) and their KMS key. Creates no values: they are set outside Terraform so no plan or state holds them (ADR-0010).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_kms_alias.secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_secretsmanager_secret.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| environment | Environment name, part of every secret name. | `string` | n/a | yes |
| services | Secret names per service, e.g. { example-app = ["api-token"] }. Names become <service>/<environment>/<name>. | `map(list(string))` | n/a | yes |
| recovery\_window\_in\_days | Days a deleted secret can be restored. 0 deletes at once (throwaway environments). | `number` | `7` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| kms\_key\_arn | KMS key encrypting the secrets; pass it to ecs-service as secrets\_kms\_key\_arns. |
| secret\_arns | Secret ARNs keyed by "<service>/<name>". |
<!-- END_TF_DOCS -->
