# 0010. Secret values outside Terraform

Status: Accepted (2026-12-06)

## Context

The first version of `50-app` generated secret values as ephemeral values and stored them with
write-only arguments, so they never reached state. A review pointed out the remaining gap: the
CI plan role has `ReadOnlyAccess`, and any provider that refreshes a secret version needs to
read its value. Anyone who can open a pull request could therefore read every secret Terraform
manages, through the plan role.

## Decision

- Terraform manages secret **containers** only: name, KMS key, tags, and who may read them
  (`modules/service-secrets`, applied by `40-platform`). It never creates or reads a value.
- Values are written outside Terraform: by a rotation function or an operator on AWS, by
  `scripts/seed-secrets.sh` locally.
- Stacks that consume secrets look them up by name (`data "aws_secretsmanager_secret"`, which
  returns metadata only) and pass the ARNs to ECS as `valueFrom`.
- Plan roles carry an explicit deny on `secretsmanager:GetSecretValue` and
  `BatchGetSecretValue`. Secrets go to Secrets Manager; Parameter Store is for configuration,
  because `ReadOnlyAccess` can decrypt `SecureString` parameters.

## Consequences

- No plan, state file, plan log or pull request can expose a secret value.
- A new secret needs one extra step (set its value) before the service that reads it starts.
  `make all` runs `make secrets` between the platform and the app.
- The integration checks assert all three: values are not in state, the plan role's
  `GetSecretValue` evaluates to `explicitDeny`, and the task still receives the values.
