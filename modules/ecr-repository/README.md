# ecr-repository

ECR repository with immutable tags, scan on push, a lifecycle policy (untagged images expire, the last N are kept) and an optional policy that lets an organization path pull and CI roles push.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ecr_lifecycle_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_lifecycle_policy) | resource |
| [aws_ecr_repository.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository) | resource |
| [aws_ecr_repository_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Repository name. | `string` | n/a | yes |
| image\_tag\_mutability | IMMUTABLE: a tag always means the same image, so a deploy is reproducible. | `string` | `"IMMUTABLE"` | no |
| keep\_last\_images | Images to keep (any tag). Older ones expire. | `number` | `30` | no |
| kms\_key\_arn | Encrypt with this KMS key. AES256 when null. | `string` | `null` | no |
| pull\_org\_paths | Organization paths (aws:PrincipalOrgPaths) whose accounts may pull, e.g. ["o-xxx/r-xxx/ou-xxx/*"]. | `list(string)` | `[]` | no |
| push\_principal\_arns | Principals (CI roles) allowed to push, from any account. | `list(string)` | `[]` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |
| untagged\_expire\_days | Untagged images (build leftovers) expire after this many days. | `number` | `7` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| name | Repository name. |
| repository\_arn | Repository ARN. |
| repository\_url | Repository URL for docker push/pull. |
<!-- END_TF_DOCS -->
