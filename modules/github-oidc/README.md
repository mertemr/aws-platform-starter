# github-oidc

GitHub Actions to AWS without stored keys. One IAM OIDC provider per account, and two kinds
of role per repository:

| Mode | Trusted token `sub` | Permissions |
|------|---------------------|-------------|
| `plan` | `repo:<owner>/<repo>:pull_request` | `ReadOnlyAccess` minus Secrets Manager values (explicit deny), state read and lock-file writes under `state_key_prefixes`. No extra policies accepted. |
| `apply` | `repo:<owner>/<repo>:environment:<env>` for each listed env | The policies you pass, state read/write under `state_key_prefixes`. |

`aud` is pinned to `sts.amazonaws.com`. Repository and environment names are exact; wildcards
are rejected.

## Immutable subjects

A repository can have immutable subjects turned on. Its tokens then carry numeric IDs:
`repo:<owner>@<owner id>/<repo>@<repository id>:pull_request`. Set `repository_ids` for such a
repository, or every role refuses its tokens. A role trusts one form, never both: the IDs keep
out a repository that later takes over the same name.

```sh
gh api repos/<owner>/<repo>/actions/oidc/customization/sub   # use_immutable_subject
gh api repos/<owner>/<repo> --jq '.owner.id, .id'
```

## Limits worth knowing

- `ReadOnlyAccess` includes `s3:GetObject` on every bucket, so a plan role can read any state
  object in its account's bucket, not only the ones under its prefixes. Keep one state bucket
  per account (this repository does) so a plan role never sees another account's state, and
  do not put secrets in state you would not show to everyone who can open a pull request.
- `ReadOnlyAccess` can decrypt SSM `SecureString` parameters. Keep secrets in Secrets Manager,
  where plan roles are denied `GetSecretValue`, and use Parameter Store for configuration.
- A `pull_request` token is issued for pull requests from branches of the same repository.
  Never use these roles from a `pull_request_target` workflow that checks out the pull
  request's code: that runs untrusted code with the base repository's token.
- Apply roles are only as safe as the GitHub environment protection rules (required reviewers,
  deployment branches) on the environments they trust.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_openid_connect_provider.github](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_openid_connect_provider) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.deny_secret_values](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.inline](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| roles | CI roles keyed by role name. mode = "plan":  trusted for pull requests of the repository; read-only plus state locking.                 Takes no extra policies: anything a PR can trigger stays read-only. mode = "apply": trusted only for jobs bound to one of `environments`, so GitHub environment                 protection rules (required reviewers) gate every apply. repository\_ids: numeric owner and repository IDs. Set them when the repository uses immutable                 subjects, leave them out when it does not (see the README). state\_bucket\_arn must be known at plan time (build it from the bucket name). | ```map(object({ repository = string repository_ids = optional(object({ owner = string, repository = string })) mode = string environments = optional(list(string), []) policy_arns = optional(list(string), []) inline_policy = optional(string) state_bucket_arn = optional(string) state_key_prefixes = optional(list(string), [""]) max_session_duration = optional(number, 3600) }))``` | n/a | yes |
| create\_provider | Create the account's GitHub OIDC provider. Set false when another stack already owns it. | `bool` | `true` | no |
| provider\_arn | Existing provider ARN, when create\_provider is false. | `string` | `null` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| provider\_arn | GitHub OIDC provider ARN. |
| role\_arns | Role ARNs keyed by role name. Use as role-to-assume in aws-actions/configure-aws-credentials. |
| subjects | Token subjects each role trusts. |
<!-- END_TF_DOCS -->
