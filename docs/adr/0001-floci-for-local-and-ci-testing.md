# 0001. Floci as the local and CI AWS emulator

Status: Accepted (2026-12-06)

## Context

The repository must be runnable by anyone, at zero cost, with no AWS account. Plan-only checks
and mocked unit tests cannot show that resources really fit together, that guardrails deny, or
that a container serves traffic. LocalStack's free tier lacks several services this design
needs (Organizations, SSO Admin, ECS with real containers). Floci (MIT) implements them,
runs ECS tasks as real Docker containers, and can enforce IAM policies and SCPs.

## Decision

Use Floci, pinned by version tag (`floci/floci:2.7.0`), for local runs and for the CI
integration job, with IAM and SCP enforcement turned on. A nightly job runs against
`floci:latest` to catch upstream changes early.

## Consequences

- Guardrails and role permissions are tested by asserting denials, not just by reading plans.
- Some behaviour is not emulated (packet routing, Spot interruption, scaling events, budget
  alerts). The design's validation matrix lists these as "needs real AWS"; no claim is made
  beyond what a run proves.
- The project depends on a young, fast-moving emulator. Pinning plus the nightly job contain that.
