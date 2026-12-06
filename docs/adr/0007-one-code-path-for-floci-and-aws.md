# 0007. One code path for Floci and AWS, guarded by account allow-list

Status: Proposed

## Context

Code that differs between the emulator and AWS is code that is not tested. The developer
machine may also hold credentials for real AWS accounts, so a local run that falls through to
real AWS must be impossible, not just unlikely.

## Decision

- Each stack's `providers.tf` takes `var.aws_endpoint` with **no default**. When it is not null,
  a `dynamic "endpoints"` block points every service at it and the `skip_*` flags turn on.
  `envs/local.tfvars` sets it to `http://localhost:4566`; `envs/dev.tfvars` and
  `envs/prod.tfvars` set it to `null` explicitly.
- Every provider sets `allowed_account_ids` from the tfvars file. Floci's accounts are
  deterministic, so a local run with real credentials fails on the account check before any call.
- The Makefile exports dummy credentials and unsets `AWS_PROFILE` for every local target.

## Consequences

- Modules never know they run on Floci.
- If the dynamic endpoints block causes trouble in provider 6.x, the fallback is the provider's
  `AWS_ENDPOINT_URL` support with the same account allow-list.
