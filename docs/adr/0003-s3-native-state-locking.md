# 0003. S3 native state locking, no DynamoDB

Status: Accepted (2026-12-06)

## Context

Terraform 1.10 added S3 native locking (`use_lockfile = true`), using conditional writes. The
DynamoDB lock table is deprecated in the S3 backend. The spike showed Floci supports the
conditional write: a second run fails with `Error acquiring the state lock ... PreconditionFailed`.

## Decision

State buckets use `use_lockfile = true`. No DynamoDB table. Buckets are versioned, KMS-encrypted,
TLS-only and block public access. Landing-zone state lives in the management account; each
member account has its own bucket for its own stacks.

## Consequences

- One resource fewer per account, and no DynamoDB permissions in CI roles.
- Requires Terraform >= 1.10 (`required_version` pins `>= 1.10`).
- Plan roles need `s3:PutObject` and `s3:DeleteObject` on `*.tflock` keys only, so they can lock
  without being able to write state.
