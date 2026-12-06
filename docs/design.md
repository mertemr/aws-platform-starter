# Design

Status: draft for review. Nothing below is built yet.

`aws-platform-starter` is a Terraform reference for two layers of AWS platform work:

1. a **landing zone**: a multi-account AWS Organization with guardrails, central identity and
   immutable audit logs;
2. a **service platform**: per-environment networking, a container runtime and CI/CD that
   deploys a containerised app with no static credentials.

Every piece is tested locally against [Floci](https://github.com/floci-io/floci), an AWS
emulator, at zero cost. The [spike results](spike-floci.md) show which parts Floci really
exercises; the [validation matrix](#validation-matrix) carries that into the design.

## Goals and non-goals

Goals:

- Code that would pass review in a real platform team: small modules, typed inputs with
  validation, secure defaults, tests.
- One command brings the whole thing up locally on Floci; CI does the same on every PR.
- Honest documentation of what a local run proves and what only real AWS can prove.

Non-goals:

- Control Tower, Account Factory for Terraform, or any other managed landing-zone product.
- EKS, databases, service mesh, multi-region failover.
- A complete security baseline (GuardDuty, Security Hub, Config rules). The design leaves
  room for an `audit` account and these services, but does not build them.

## Architecture

```mermaid
flowchart TB
  subgraph org["AWS Organization (management account)"]
    direction TB
    scp["SCP baseline<br/>deny leave-org, region allow-list,<br/>protect CloudTrail/Config, deny root"]
    idc["IAM Identity Center<br/>permission sets + group assignments"]
    trail["Organization CloudTrail"]
    state0["State bucket: landing zone"]

    subgraph sec["OU: Security"]
      logs["log-archive<br/>KMS + Object Lock bucket"]
    end
    subgraph infra["OU: Infrastructure"]
      shared["shared-services<br/>ECR (build once, promote)"]
    end
    subgraph wl["OU: Workloads"]
      subgraph dev["OU: Dev"]
        wdev["workload-dev"]
      end
      subgraph prod["OU: Prod"]
        wprod["workload-prod"]
      end
    end
  end

  trail --> logs
  gha["GitHub Actions<br/>OIDC, no static keys"] -->|plan / apply roles| wdev & wprod & shared

  subgraph platform["Per workload account"]
    vpc["VPC: public + private subnets, NAT"]
    alb["Shared ALB, host-based rules"]
    ecs["ECS cluster<br/>FARGATE base + FARGATE_SPOT"]
    svc["ECS service: example app<br/>secrets via valueFrom"]
    budget["Budgets + cost allocation tags"]
    state1["State bucket: account"]
  end
  wdev -.-> platform
  shared -->|image pull| svc
  alb --> svc
```

### Accounts

| Account | OU | Purpose |
|---------|----|---------|
| management | root | Organization, SCPs, Identity Center, organization trail, landing-zone state. Nothing else runs here. |
| log-archive | Security | Object Lock bucket and KMS key that receive the organization trail. |
| shared-services | Infrastructure | ECR repositories. Images are built once and pulled by every workload account. |
| workload-dev | Workloads/Dev | Service platform, dev environment. |
| workload-prod | Workloads/Prod | Service platform, prod environment. |

An `audit` (security tooling) account is a natural next step and is listed as future work.

### SCP baseline

Attached at the root unless noted. Each statement is a separate, toggleable policy so a team
can adopt them one at a time.

| Policy | Effect |
|--------|--------|
| `deny-leave-organization` | Deny `organizations:LeaveOrganization`. |
| `region-allow-list` | Deny everything outside an allow-list of regions, except global services (IAM, Organizations, STS, Route 53, CloudFront, Budgets, Support, and the rest of the usual list). Exempts a break-glass role. |
| `protect-audit` | Deny stopping, deleting or changing CloudTrail and AWS Config, and deny deleting or reconfiguring the log-archive bucket. Exempts the role Terraform uses in the management account. |
| `deny-root` | Deny all actions for `arn:aws:iam::*:root` in member accounts. Attached to Workloads and Infrastructure, not to the root. |

## Repository layout

```text
.
├── modules/                  # reusable, provider-agnostic, no backend, no provider blocks
│   ├── organization/         # org, OUs (nested), accounts
│   ├── scp-baseline/         # SCP documents + attachments
│   ├── identity-center/      # permission sets, managed/inline policies, group assignments
│   ├── org-trail/            # KMS key + Object Lock bucket (log-archive) and the trail (management)
│   ├── state-backend/        # S3 state bucket: versioning, KMS, TLS-only, public access block
│   ├── github-oidc/          # OIDC provider + plan/apply roles per repo and environment
│   ├── network/              # VPC, public/private subnets over N AZs, IGW, NAT (single or per AZ)
│   ├── ecr-repository/       # repository, lifecycle, scan on push, immutable tags, org pull policy
│   ├── ecs-cluster/          # cluster, capacity providers, Container Insights, shared ALB
│   ├── ecs-service/          # task def, service, target group + rule, autoscaling, IAM, logs, secrets
│   └── budgets/              # account budget + tag budgets + notifications
├── stacks/                   # root modules: one state file each
│   ├── 00-bootstrap/         # management account state bucket (local state, then migrated)
│   ├── 10-organization/      # organization + scp-baseline + identity-center
│   ├── 11-log-archive/       # org-trail (two providers: management + log-archive)
│   ├── 20-account-baseline/  # per account: state-backend, github-oidc, budgets
│   ├── 30-shared-services/   # ecr-repository
│   ├── 40-platform/          # per env: network + ecs-cluster
│   └── 50-app/               # per env: ecs-service for the example app
├── app/                      # example Go service + multi-arch Dockerfile
├── envs/                     # tfvars per target: local (Floci), dev, prod
├── tests/integration/        # scripts the Floci integration job runs (smoke + guardrail asserts)
├── compose.yaml              # Floci, pinned, same file for local and CI
├── Makefile                  # up, bootstrap, apply-all, smoke, test, down
├── .github/workflows/        # ci, integration, deploy + reusable workflows
└── docs/                     # design, ADRs, spike results
```

Modules never declare `provider` or `backend` blocks; stacks do. Stacks with more than one
account use provider aliases and pass them in with `providers = { ... }`.

Numbered stack names give the apply order. `make apply-all` runs them in that order.

## Modules

Inputs and outputs below are the public contract. Every module also takes `tags` (map,
default `{}`) for resource-level tags on top of the provider's `default_tags`.

### organization

| Inputs | Outputs |
|--------|---------|
| `organizational_units`: map of `{ parent = optional(string) }` keyed by path, e.g. `Workloads/Dev` | `organization_id`, `root_id` |
| `accounts`: map of `{ email, ou, close_on_deletion = optional(bool, false) }` | `ou_ids` (map path ⇒ id) |
| `service_access_principals`: list(string) | `account_ids` (map name ⇒ id) |
| `enabled_policy_types`: list(string), default `["SERVICE_CONTROL_POLICY"]` | |

Nested OUs are built from the path keys, up to the AWS limit of five levels. Validation
rejects an account whose `ou` is not a declared path.

### scp-baseline

| Inputs | Outputs |
|--------|---------|
| `allowed_regions`: list(string), non-empty | `policy_ids` (map name ⇒ id) |
| `targets`: map of policy name ⇒ list of root/OU/account IDs | |
| `exempt_principal_arns`: list(string), break-glass + Terraform roles | |
| `protected_bucket_arns`: list(string), log-archive bucket | |
| `enabled`: set(string) of policy names, default all | |

Documents are built with `aws_iam_policy_document` and checked in tests against the SCP size
limit (5,120 characters).

### identity-center

| Inputs | Outputs |
|--------|---------|
| `permission_sets`: map of `{ description, session_duration, managed_policy_arns, inline_policy = optional(string) }` | `permission_set_arns` |
| `groups`: map of `{ description }`, created in the Identity Store | `group_ids` |
| `assignments`: list of `{ group, permission_set, account_id }` | |

Default permission sets in `stacks/10-organization`: `PlatformAdmin`, `Developer`
(power user, no IAM), `ReadOnly`, `Billing`.

### org-trail

Needs two providers: `aws` (management) and `aws.log_archive`.

| Inputs | Outputs |
|--------|---------|
| `bucket_name` | `trail_arn` |
| `object_lock_mode`: `GOVERNANCE` or `COMPLIANCE` (validated), default `COMPLIANCE` | `bucket_arn` |
| `retention_days`: number, default 365 | `kms_key_arn` |
| `organization_id` | |
| `lifecycle_glacier_after_days`: default 90 | |

Bucket: versioning, Object Lock default retention, KMS (key policy lets CloudTrail encrypt and
the organization decrypt), public access block, TLS-only policy, CloudTrail write limited by
`aws:SourceArn`. Trail: organization trail, multi-region, global events, log-file validation.

### state-backend

| Inputs | Outputs |
|--------|---------|
| `bucket_name` | `bucket_name`, `bucket_arn` |
| `kms_key_arn`: optional; creates a key when null | `kms_key_arn` |
| `noncurrent_version_expiration_days`: default 90 | `backend_config` (map, for `-backend-config`) |

S3 native locking (`use_lockfile = true`); no DynamoDB table. See ADR-0003.

### github-oidc

| Inputs | Outputs |
|--------|---------|
| `create_provider`: bool, default true (one provider per account) | `provider_arn` |
| `roles`: map of `{ repository, environments = list(string), branch = optional(string), mode = "plan" or "apply", policy_arns, state_bucket_arn }` | `role_arns` |

Trust policy pins `aud = sts.amazonaws.com` and an exact `sub`:
`repo:<owner>/<repo>:environment:<env>` for apply roles,
`repo:<owner>/<repo>:pull_request` for plan roles. Wildcard subjects are rejected by
variable validation. Plan roles get `ReadOnlyAccess` plus state-bucket read and lock-file write;
apply roles get a scoped policy. See ADR-0004.

### network

| Inputs | Outputs |
|--------|---------|
| `cidr_block`, `az_count` (2–3), `nat_mode`: `none`, `single`, `per_az` | `vpc_id`, `public_subnet_ids`, `private_subnet_ids` |
| `flow_logs`: bool, default true | `nat_gateway_ids` |

Subnets are carved with `cidrsubnets()`. `single` NAT for dev, `per_az` for prod: a cost
trade-off written into the env tfvars.

### ecr-repository

| Inputs | Outputs |
|--------|---------|
| `name`, `image_tag_mutability` default `IMMUTABLE` | `repository_url`, `repository_arn` |
| `keep_tagged`: default 30, `untagged_expire_days`: default 7 | |
| `pull_principal_org_paths`: list(string), e.g. `o-xxx/r-xxx/ou-workloads/*` | |

### ecs-cluster

| Inputs | Outputs |
|--------|---------|
| `name`, `vpc_id`, `public_subnet_ids` | `cluster_arn`, `cluster_name` |
| `default_strategy`: list of `{ capacity_provider, base, weight }` | `alb_arn`, `alb_dns_name`, `https_listener_arn` or `http_listener_arn`, `alb_security_group_id` |
| `certificate_arn`: optional; HTTP-only when null (Floci) | |
| `container_insights`: default `enabled` | |

One shared ALB per environment. Services attach listener rules to it. Spike finding: locally
all ALBs share one address and port, so a shared ALB is also what works on Floci.

### ecs-service

| Inputs | Outputs |
|--------|---------|
| `name`, `cluster_arn`, `image`, `cpu`, `memory`, `container_port` | `service_name`, `task_definition_arn` |
| `capacity`: `{ on_demand_base = 1, on_demand_weight = 1, spot_weight = 3 }` | `target_group_arn` |
| `environment`: map(string) | `task_role_arn`, `execution_role_arn` |
| `secrets`: map of name ⇒ Secrets Manager or SSM ARN (injected with `valueFrom`) | `log_group_name` |
| `listener_arn`, `host_headers` or `path_patterns`, `rule_priority` | |
| `autoscaling`: `{ min, max, cpu_target, memory_target }` | |
| `health_check_path`, `deployment_circuit_breaker` (default on, with rollback) | |
| `architecture`: `X86_64` or `ARM64` (default `ARM64`, Graviton) | |

The execution role only gets read access to the exact secret and parameter ARNs passed in.
The `desired_count` is ignored after create so autoscaling owns it.

### budgets

| Inputs | Outputs |
|--------|---------|
| `account_id` (required: the spike showed Floci needs it, and it is explicit on AWS too) | `budget_ids` |
| `monthly_limit_usd`, `alert_thresholds` (default `[80, 100]` forecasted + actual) | |
| `tag_budgets`: map of `{ tag_key, tag_value, limit_usd }` | |
| `notification_emails` or `sns_topic_arn` | |

Cost allocation tags come from provider `default_tags` in every stack:
`Project`, `Environment`, `Owner`, `CostCenter`, `ManagedBy = terraform`, `Repository`.
Activating them as cost allocation tags is an account-level, manual or Cost Explorer API step,
documented in the runbook; Floci returns synthetic data for it.

## Providers and the local switch

Every stack has the same `providers.tf` shape:

- `allowed_account_ids` is always set. Locally it is the Floci account IDs. A run with real
  credentials against a local tfvars file therefore fails before any API call.
- `var.aws_endpoint` has no default. Locally it is `http://localhost:4566`; for real AWS it is
  set to `null` on purpose in `envs/dev.tfvars` and `envs/prod.tfvars`. A `dynamic "endpoints"`
  block fills every service with it when not null, and the `skip_*` flags follow it.
- `default_tags` carries the cost allocation tags.

This keeps one code path for Floci and AWS. See ADR-0007.

## State layout

| Stack | Account | State bucket | Key |
|-------|---------|--------------|-----|
| 00-bootstrap | management | management bucket (migrated into itself) | `bootstrap.tfstate` |
| 10-organization | management | management bucket | `organization.tfstate` |
| 11-log-archive | management + log-archive | management bucket | `log-archive.tfstate` |
| 20-account-baseline | each member account | management bucket | `account-baseline/<account>.tfstate` |
| 30-shared-services | shared-services | shared-services bucket | `ecr.tfstate` |
| 40-platform | workload-<env> | workload-<env> bucket | `platform.tfstate` |
| 50-app | workload-<env> | workload-<env> bucket | `app/example.tfstate` |

Landing-zone state stays in the management account, readable only by the landing-zone roles.
Workload state lives in each workload account, so workload CI never touches management.
Cross-stack values are read with `terraform_remote_state` only where the reader already has
access (same account); otherwise they are passed as variables or looked up with data sources.

## Example app

`app/`: a small Go HTTP service.

- `GET /` returns JSON with the version, environment and which secrets are present (never
  their values). `GET /healthz` for the ALB.
- Always sends `Content-Length` (spike finding 12).
- Multi-stage Dockerfile, `CGO_ENABLED=0` cross-compile with `GOARCH` from BuildKit, distroless
  static non-root runtime. Multi-arch (`linux/amd64`, `linux/arm64`) without QEMU because Go
  cross-compiles natively. Unit tests with `go test`.

## CI/CD

```mermaid
flowchart LR
  pr["Pull request"] --> static["ci.yml<br/>fmt, validate, tflint, trivy,<br/>terraform test, go test, image build"]
  pr --> integ["integration.yml<br/>Floci: apply all stacks,<br/>smoke + guardrail asserts,<br/>OIDC assume with real GitHub token"]
  pr --> plan["deploy.yml: plan<br/>OIDC plan role, comment on PR"]
  main["Push to main"] --> apply_dev["deploy.yml: apply dev"]
  apply_dev --> gate{{"environment: prod<br/>required reviewers"}}
  gate --> apply_prod["apply prod"]
```

### `ci.yml` (every PR and push)

- `terraform fmt -check -recursive`.
- `terraform validate` for every module and stack (matrix from a directory listing).
- `tflint --recursive` with the AWS ruleset, pinned.
- Trivy `config` scan with SARIF upload to code scanning (ADR-0006).
- `terraform test` per module with `mock_provider "aws"`: no network, no credentials.
- App: `go vet`, `go test`, `hadolint`, multi-arch `docker buildx build` with GitHub Actions
  cache, Trivy image scan.
- Actions pinned by commit SHA, `permissions: {}` at the top, least privilege per job,
  `zizmor` over the workflows.

### `integration.yml` (every PR, and nightly against `floci:latest` as an early warning)

1. Start Floci with `docker compose up --wait` from the same `compose.yaml` used locally.
   Not a `services:` container: Floci needs the Docker socket, a named user-defined network
   for ECS task containers, and a published ALB port; the job network name of a service
   container is not known ahead of time.
2. `make bootstrap apply-all ENV=local`.
3. Build the app, push to the Floci ECR of `shared-services`, roll the ECS service.
4. Assertions (`tests/integration/`):
   - `curl` the app through the ALB, check status, version and that secrets are present;
   - tasks are spread over `FARGATE` and `FARGATE_SPOT` with the on-demand base;
   - SCP guardrails deny: leave-org, out-of-region call, `cloudtrail:StopLogging`, root actions;
   - plan role cannot write; apply role can;
   - Object Lock refuses deletion of a trail log object;
   - **OIDC**: request a real GitHub OIDC token (`id-token: write`), call
     `AssumeRoleWithWebIdentity` on Floci, which verifies it against GitHub's JWKS; check the
     matching `sub` is accepted and a wrong environment `sub` is refused.
5. `terraform destroy` for `50-app` and `40-platform` (proves clean teardown), then
   `docker compose down -v`. The landing zone is not destroyed: closed accounts and Object Lock
   refuse it by design (spike finding 20).

### `deploy.yml` (real AWS, disabled until configured)

- Runs only when the repository variable `AWS_DEPLOY_ENABLED == 'true'`.
- Reusable workflow `_terraform.yml` (`workflow_call`): inputs `stack`, `environment`, `mode`.
  Plan on PR with the plan role, posts a summary to the PR; apply on `main` with the apply role,
  dev first, prod behind the `prod` environment's required reviewers.
- Saved plan files are applied as-is (`terraform apply plan.tfplan`), so what was reviewed is
  what is applied.

## Test strategy

| Layer | Tool | What it proves | Where |
|-------|------|----------------|-------|
| Static | fmt, validate, tflint, trivy, zizmor | Style, syntax, provider rules, known misconfigurations | ci.yml |
| Unit | `terraform test` + `mock_provider` | Variable validation, naming, policy documents (SCP size, trust `sub`), conditional resources, outputs | ci.yml, per module |
| Integration | Floci + shell/`aws` CLI asserts | Real API calls, ordering, cross-account roles, guardrail enforcement, a running container behind an ALB | integration.yml |
| Real AWS | `deploy.yml` plan/apply | Networking, Spot, scaling, alerts, sign-in | user-run, not in CI by default |

Unit tests use `command = plan` against mocked providers and `expect_failures` for validation
rules. Module tests that need provider-computed values set them with `override_resource`.

## Validation matrix

What the local run proves, based on the [spike](spike-floci.md):

| Capability | Floci (CI) | Needs real AWS |
|------------|-----------|----------------|
| Organization, OUs, accounts | Yes | Account email verification, closing accounts for real |
| SCP enforcement | Yes, with enforcement on | Global-service exemptions on every AWS API |
| Identity Center permission sets and assignments | Control plane | Sign-in, portal, SCIM from an IdP |
| Cross-account `AssumeRole` | Yes | |
| IAM policy enforcement (plan vs apply role) | Yes, with enforcement on | Exotic condition keys |
| GitHub OIDC trust | Yes, inside GitHub Actions with a real token | Running from outside Actions |
| Org CloudTrail delivery to Object Lock bucket | Delivery + lock | Digest validation, other-account events |
| S3 backend with native locking | Yes | |
| VPC, subnets, NAT, routes | Resources only | Packet routing, NAT egress |
| Security groups | Resources only | Traffic filtering (Floci can enforce with nftables; not used) |
| ECR push, lifecycle | Push yes, lifecycle sweep | Scan findings, cross-account pull policy enforcement |
| ECS Fargate + Spot capacity split | Yes, real containers | Spot interruption, Fargate platform behaviour |
| Secrets via `valueFrom` | Yes | KMS grants on customer-managed keys |
| ALB routing to tasks | HTTP yes | HTTPS with ACM, WAF |
| Autoscaling | Registration | Scaling events |
| Budgets, cost allocation tags | Resources only | Spend, alerts, tag activation |

## Risks found in the spike, still open

- Cross-account ECR pull (`shared-services` repo, `workload-dev` task): Floci pulls through the
  host Docker daemon, so it will likely work, but the repository policy is not enforced.
  Fallback: one repository per workload account.
- `dynamic "endpoints"` in the provider block: standard HCL, but not yet run against
  `hashicorp/aws` 6.x on Floci. Fallback: `AWS_ENDPOINT_URL` environment variable, which the
  provider honours, plus `allowed_account_ids` as the safety net.
- Floci release cadence is fast (2.4 to 2.6 in a month). The image is pinned; a nightly job on
  `latest` gives early warning.
