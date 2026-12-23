# 0004. GitHub OIDC with separate plan and apply roles

Status: Accepted (2026-12-06)

## Context

Static AWS keys in CI secrets leak and never expire. GitHub Actions can exchange a short-lived
OIDC token for AWS credentials. A single role for both plan and apply means any pull request,
including one from a compromised branch, runs with write access.

## Decision

- One IAM OIDC provider per account for `token.actions.githubusercontent.com`.
- A **plan** role per repository: trust `sub = repo:<owner>/<repo>:pull_request`, read-only
  plus state read and lock-file write, an explicit deny on Secrets Manager values (ADR-0010),
  and no way to attach further policies.
- An **apply** role per repository and environment: trust
  `sub = repo:<owner>/<repo>:environment:<env>`, so only jobs that passed the environment's
  protection rules (required reviewers for prod) can assume it.
- Pull requests plan against dev only. The prod account has no plan role at all
  (`create_plan_role = false`), so editing the workflow cannot widen a pull request to prod.
- `aud` is pinned to `sts.amazonaws.com`. Wildcard `sub` values are rejected by variable validation.
- A repository with immutable subjects sends `repo:<owner>@<owner id>/<repo>@<repository id>:...`.
  With `repository_ids` set, the roles trust that form and not the name-only one (added
  2026-12-24, after the first pull request run showed the plan role refusing a real token).

## Consequences

- No long-lived credentials anywhere.
- The CI integration job proves the trust policy: it fetches a real GitHub token and calls
  `AssumeRoleWithWebIdentity` on Floci, which verifies the signature against GitHub's JWKS.
  A token for the wrong environment must be refused. This only runs inside GitHub Actions.
- Forks cannot plan against real AWS. That is intended.
