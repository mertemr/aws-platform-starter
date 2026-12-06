# envs/aws

Example values for a real AWS organization. Every account ID, domain and certificate here is
a placeholder: replace them before the first `scripts/tf.sh aws ...` run.

- `accounts.json` and `organization.json` are what `scripts/export-org.sh aws` writes after
  `10-organization` is applied. Commit the real ones: they are identifiers, not secrets.
- `aws_endpoint = null` in `common.tfvars` is deliberate. Every stack requires the variable,
  so a run must state whether it targets Floci or AWS.
- The provider's `allowed_account_ids` makes a run fail before any API call if the
  credentials belong to a different account than these files name.
