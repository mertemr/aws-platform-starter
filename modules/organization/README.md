# organization

AWS Organization with all features, OUs declared by path (`Workloads/Prod`, up to three levels) and member accounts placed in them. Every account gets `OrganizationAccountAccessRole`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_organizations_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_account) | resource |
| [aws_organizations_organization.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organization) | resource |
| [aws_organizations_organizational_unit.level1](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organizational_unit) | resource |
| [aws_organizations_organizational_unit.level2](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organizational_unit) | resource |
| [aws_organizations_organizational_unit.level3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organizational_unit) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| organizational\_units | OUs keyed by path. A path names its parents: "Workloads/Prod" is the OU "Prod" under "Workloads". Parents must be declared too. Up to three levels. | `set(string)` | n/a | yes |
| account\_access\_role\_name | Role Organizations creates in each new account for the management account. | `string` | `"OrganizationAccountAccessRole"` | no |
| accounts | Member accounts keyed by name. `ou` is an OU path from organizational\_units. | ```map(object({ email = string ou = string close_on_deletion = optional(bool, false) tags = optional(map(string), {}) }))``` | `{}` | no |
| enabled\_policy\_types | Organization policy types to enable on the root. | `list(string)` | ```[ "SERVICE_CONTROL_POLICY" ]``` | no |
| service\_access\_principals | AWS services trusted to act across the organization. | `list(string)` | ```[ "cloudtrail.amazonaws.com", "config.amazonaws.com", "sso.amazonaws.com" ]``` | no |
| tags | Extra tags for OUs and accounts. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| account\_ids | Member account IDs keyed by name. |
| management\_account\_id | Management account ID. |
| organization\_arn | Organization ARN. |
| organization\_id | Organization ID (o-...). |
| ou\_arns | OU ARNs keyed by path. |
| ou\_ids | OU IDs keyed by path. |
| root\_id | Root ID (r-...). |
<!-- END_TF_DOCS -->
