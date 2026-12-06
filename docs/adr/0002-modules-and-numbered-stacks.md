# 0002. Reusable modules plus numbered root stacks

Status: Accepted (2026-12-06)

## Context

A single root module for the whole platform gives a huge blast radius and slow plans. One root
per resource gives too many states to orchestrate. Teams also need to reuse the building blocks
without the opinions of this repository.

## Decision

- `modules/`: reusable modules with no provider or backend blocks, each with its own
  `terraform test` suite and README.
- `stacks/NN-name/`: root modules, one state file each, applied in numeric order. Stacks pick
  the account (provider), the backend and the environment (`envs/*.tfvars`).
- Stacks that span accounts use provider aliases passed into modules.
- Modules are consumed by relative path here. They are shaped so they could be published to a
  private registry unchanged.

## Consequences

- Blast radius per apply is one stack in one account.
- Cross-stack values flow through outputs, data sources or variables; `terraform_remote_state`
  only within one account.
- Ordering is a convention (numbers + Makefile), not a tool. Terragrunt or Terramate would add
  dependency graphs but also another tool to learn; not worth it at this size.
