# budgets

Monthly cost budget for an account plus budgets per cost allocation tag, with forecasted and actual alerts to email or SNS.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_budgets_budget.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/budgets_budget) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| account\_id | Account the budgets belong to. Required: the API needs it, and Floci cannot infer it. | `string` | n/a | yes |
| monthly\_limit\_usd | Monthly cost budget for the whole account. | `number` | n/a | yes |
| name\_prefix | Prefix for budget names. | `string` | n/a | yes |
| alerts | Alert thresholds in percent of the limit, on actual and on forecasted spend. | ```list(object({ threshold = number type = string }))``` | ```[ { "threshold": 80, "type": "FORECASTED" }, { "threshold": 100, "type": "FORECASTED" }, { "threshold": 100, "type": "ACTUAL" } ]``` | no |
| notification\_emails | Email subscribers for every alert. | `list(string)` | `[]` | no |
| sns\_topic\_arns | SNS topics for every alert (chat integrations, paging). | `list(string)` | `[]` | no |
| tag\_budgets | Extra monthly budgets scoped to a cost allocation tag, e.g. per service or team. | ```map(object({ tag_key = string tag_value = string limit_usd = number }))``` | `{}` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| budget\_names | Budget names keyed by budget. |
<!-- END_TF_DOCS -->
