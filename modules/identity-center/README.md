# identity-center

IAM Identity Center permission sets (managed and inline policies), Identity Store groups or groups synced from an IdP, and group-to-account assignments.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_identitystore_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/identitystore_group) | resource |
| [aws_ssoadmin_account_assignment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_account_assignment) | resource |
| [aws_ssoadmin_managed_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_managed_policy_attachment) | resource |
| [aws_ssoadmin_permission_set.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_permission_set) | resource |
| [aws_ssoadmin_permission_set_inline_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_permission_set_inline_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| permission\_sets | Permission sets keyed by name. | ```map(object({ description = string session_duration = optional(string, "PT4H") managed_policy_arns = optional(list(string), []) inline_policy = optional(string) }))``` | n/a | yes |
| assignments | Which group gets which permission set in which account, keyed by a static label (e.g. "developers/dev") so plans work before account IDs exist. | ```map(object({ group = string permission_set = string account_id = string }))``` | `{}` | no |
| external\_group\_ids | Group IDs synced from an external IdP, keyed by the name used in assignments. | `map(string)` | `{}` | no |
| groups | Identity Store groups keyed by display name. With an external IdP (SCIM) leave empty and reference synced groups by name in assignments. | `map(object({ description = optional(string, "") }))` | `{}` | no |
| tags | Extra tags for permission sets. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| group\_ids | Group IDs keyed by name (created and external). |
| identity\_store\_id | Identity Store ID. |
| instance\_arn | IAM Identity Center instance ARN. |
| permission\_set\_arns | Permission set ARNs keyed by name. |
<!-- END_TF_DOCS -->
