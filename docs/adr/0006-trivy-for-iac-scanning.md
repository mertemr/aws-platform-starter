# 0006. Trivy for IaC and image scanning

Status: Accepted (2026-12-06)

## Context

Options: Checkov, Trivy (which absorbed tfsec), KICS. The repository scans both Terraform and a
container image.

## Decision

Use Trivy for both: `trivy config` for Terraform (with SARIF upload to GitHub code scanning) and
`trivy image` for the app image. Accepted findings are suppressed inline with a reason
(`#trivy:ignore:<id>` plus a comment), never globally.

## Consequences

- One tool, one database, one suppression syntax for IaC and images.
- Checkov has more AWS policies and graph checks; if a gap shows up, Checkov can run alongside
  without changing the module code.
