# scp-baseline

Baseline service control policies, adoptable one at a time: deny leaving the organization, region allow-list, audit protection (CloudTrail, Config, log-archive bucket, tagged audit KMS keys, exempt roles), deny member-account root. Policies are rendered with `jsonencode` so tests can read them; a precondition keeps each under the 5,120-character SCP limit.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_organizations_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_policy) | resource |
| [aws_organizations_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_policy_attachment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| allowed\_regions | Regions where regional services may be used. | `list(string)` | n/a | yes |
| targets | Where to attach each policy: policy name => { label => root, OU or account ID }. Labels are static names chosen by the caller ("root", "workloads"), so the plan works even when the IDs are only known after apply. | `map(map(string))` | n/a | yes |
| enabled | Policies to create. Adopt them one at a time by listing only some. | `set(string)` | ```[ "deny-leave-organization", "region-allow-list", "protect-audit", "deny-root" ]``` | no |
| exempt\_principal\_arns | Role ARN patterns not bound by region-allow-list and protect-audit: break-glass and the landing-zone deployer. Exemption is by name, so protect-audit also stops everyone else from creating, editing or deleting roles that match these patterns. | `list(string)` | `[]` | no |
| global\_service\_actions | Actions exempt from the region allow-list because they are global or served from us-east-1. | `list(string)` | ```[ "account:*", "acm:*", "aws-marketplace:*", "aws-portal:*", "budgets:*", "ce:*", "cloudfront:*", "cur:*", "globalaccelerator:*", "health:*", "iam:*", "identitystore:*", "organizations:*", "pricing:*", "route53:*", "route53domains:*", "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:PutAccountPublic*", "shield:*", "sso:*", "sts:*", "support:*", "trustedadvisor:*", "waf:*", "wafv2:*" ]``` | no |
| name\_prefix | Prefix for policy names. | `string` | `"baseline"` | no |
| protected\_bucket\_arns | Log-archive buckets nobody but exempt principals may reconfigure or delete. | `list(string)` | `[]` | no |
| protection\_tag | Tag key and value that mark audit resources (the trail KMS key). Tagged resources cannot be disabled, deleted, re-keyed or untagged by anyone but exempt principals. | ```object({ key = string value = string })``` | ```{ "key": "aps:protection", "value": "audit" }``` | no |
| tags | Extra tags for the policies. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| documents | Rendered policy documents keyed by policy name. |
| policy\_ids | SCP IDs keyed by policy name. |
<!-- END_TF_DOCS -->
