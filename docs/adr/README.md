# Architecture decision records

Format: [MADR](https://adr.github.io/madr/)-style, short. Status is `Proposed` until the design is approved.

| ADR | Title | Status |
|-----|-------|--------|
| [0001](0001-floci-for-local-and-ci-testing.md) | Floci as the local and CI AWS emulator | Proposed |
| [0002](0002-modules-and-numbered-stacks.md) | Reusable modules plus numbered root stacks | Proposed |
| [0003](0003-s3-native-state-locking.md) | S3 native state locking, no DynamoDB | Proposed |
| [0004](0004-github-oidc-split-plan-apply-roles.md) | GitHub OIDC with separate plan and apply roles | Proposed |
| [0005](0005-fargate-spot-with-on-demand-base.md) | Fargate Spot with an on-demand base | Proposed |
| [0006](0006-trivy-for-iac-scanning.md) | Trivy for IaC and image scanning | Proposed |
| [0007](0007-one-code-path-for-floci-and-aws.md) | One code path for Floci and AWS, guarded by account allow-list | Proposed |
| [0008](0008-immutable-org-trail-in-log-archive.md) | Immutable organization trail in a log-archive account | Proposed |
| [0009](0009-shared-alb-per-environment.md) | One shared ALB per environment | Proposed |
