# 0007. One code path for Floci and AWS, guarded by account allow-list

Status: Accepted (2026-12-06)

## Context

Code that differs between the emulator and AWS is code that is not tested. The developer
machine may also hold credentials for real AWS accounts, so a local run that falls through to
real AWS must be impossible, not just unlikely.

## Decision

- Each stack's `providers.tf` takes `var.aws_endpoint` with **no default**. When it is not null,
  a `dynamic "endpoints"` block points every service at it and the `skip_*` flags turn on.
  `envs/local.tfvars` sets it to `https://localhost:4566` (ADR-0011); `envs/dev.tfvars` and
  `envs/prod.tfvars` set it to `null` explicitly.
- Every provider sets `allowed_account_ids` to the stack's target account, which `scripts/tf.sh`
  resolves: from `envs/aws/accounts.json` on AWS, from the IDs Floci generated on a local run
  (the management account is always `000000000000` there). A local run with real credentials
  fails on the account check before any call.
- `scripts/tf.sh` and `tests/integration/lib.sh` unset `AWS_PROFILE`, point the AWS config files
  at `/dev/null` and export dummy keys for every local command. They also set `AWS_ENDPOINT_URL`
  to Floci, which catches any service an `endpoints` block misses (ADR-0011).

## Consequences

- Modules never know they run on Floci.
- If the dynamic endpoints block causes trouble in provider 6.x, the fallback is the provider's
  `AWS_ENDPOINT_URL` support with the same account allow-list.
