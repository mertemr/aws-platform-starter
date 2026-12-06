# github-oidc

GitHub Actions to AWS without stored keys. One IAM OIDC provider per account, and two kinds
of role per repository:

| Mode | Trusted token `sub` | Permissions |
|------|---------------------|-------------|
| `plan` | `repo:<owner>/<repo>:pull_request` | `ReadOnlyAccess` minus Secrets Manager values (explicit deny), state read and lock-file writes under `state_key_prefixes`. No extra policies accepted. |
| `apply` | `repo:<owner>/<repo>:environment:<env>` for each listed env | The policies you pass, state read/write under `state_key_prefixes`. |

`aud` is pinned to `sts.amazonaws.com`. Repository and environment names are exact; wildcards
are rejected.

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
