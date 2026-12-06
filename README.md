# aws-platform-starter

A multi-account AWS landing zone and a container service platform, in Terraform, tested end
to end on every pull request against the [Floci](https://github.com/floci-io/floci) AWS
emulator. No AWS account and no cost needed to run all of it.

- **Landing zone**: AWS Organizations with OUs and member accounts, an SCP baseline that is
  *asserted to deny*, IAM Identity Center permission sets, and an organization CloudTrail into an
  Object Lock bucket in a separate log-archive account.
- **Service platform**: per-account state buckets, GitHub OIDC roles split into plan and apply,
  VPC, ECS on Fargate with a Fargate Spot share behind a shared ALB, ECR built once and promoted,
  secrets injected with `valueFrom` and kept out of Terraform, budgets on cost allocation tags.
- **CI/CD**: static checks and 71 `terraform test` runs on mocked providers; an integration job
  that applies every stack on Floci, deploys the app twice, and checks guardrails, traffic,
  secrets and a real GitHub OIDC token; a gated deploy workflow for real AWS.

## Architecture

```mermaid
flowchart TB
  subgraph org["AWS Organization: management account"]
    direction TB
    scp["SCP baseline"]
    idc["IAM Identity Center"]
    trail["Organization CloudTrail"]
    subgraph sec["OU Security"]
      logs["log-archive<br/>Object Lock bucket + KMS"]
    end
    subgraph infra["OU Infrastructure"]
      shared["shared-services<br/>ECR"]
    end
    subgraph wl["OU Workloads"]
      dev["workload-dev"]
      prod["workload-prod"]
    end
  end
  trail --> logs
  gha["GitHub Actions (OIDC)"] -->|plan / apply roles| dev & prod & shared

  subgraph platform["in each workload account"]
    vpc["VPC, public + private subnets, NAT"]
    alb["shared ALB, host rules"]
    ecs["ECS: FARGATE base + FARGATE_SPOT"]
    sm["Secrets Manager + KMS"]
    budget["budgets"]
  end
  dev -.- platform
  shared -->|image pull| ecs
  alb --> ecs
  sm -->|valueFrom| ecs
```

Details: [docs/design.md](docs/design.md). Decisions: [docs/adr/](docs/adr/README.md).

## Run it locally

Needs Docker, Terraform >= 1.10, the AWS CLI v2, Python 3 and GNU Make. Nothing touches real
AWS: every command runs through `scripts/tf.sh` or `tests/integration/lib.sh`, which unset
`AWS_PROFILE`, use dummy keys and localhost endpoints, and every provider refuses any account
but the one it targets.

```bash
make up
```

```bash
make all
```

```bash
make smoke
```

```bash
curl -H 'Host: example-app.dev.local' http://localhost:18080/
```

```bash
make down
```

`make all` applies the stacks in order (bootstrap, organization, log archive, account
baselines, shared services, platform), seeds the secrets, builds and pushes the app, and deploys
it. `make test` runs the static checks and unit tests without Floci. `make help` lists the rest.

## Layout

```text
modules/              12 reusable modules, each with a terraform test suite
stacks/00-bootstrap   management state bucket (migrates its own state into it)
stacks/10-organization  OUs, accounts, SCPs, Identity Center
stacks/11-log-archive   organization trail, Object Lock bucket in log-archive
stacks/20-account-baseline  per member account: state bucket, GitHub OIDC roles, budgets
stacks/30-shared-services   ECR, pullable by the Workloads OU
stacks/40-platform    per env: VPC, ECS cluster, shared ALB, secret containers
stacks/50-app         per env: the example service
app/                  Go service, multi-arch distroless image
envs/local, envs/aws  values per target (AWS values are placeholders)
tests/integration/    assertions run against Floci
```

## What is proven where

| | Floci, in CI | Needs real AWS |
|---|---|---|
| Organization, OUs, accounts, Identity Center assignments | asserted | sign-in, SCIM |
| SCPs deny leave-org, out-of-region calls, trail tampering, audit-key tampering, role takeover, root | asserted | global-service edge cases |
| GitHub OIDC trust: real token accepted for the right `sub`, refused otherwise; forged token refused | asserted (in Actions) | |
| Plan role cannot read secret values; secret values absent from state | asserted | |
| Object Lock refuses deletes; trail is org-wide, multi-region, validated | asserted | |
| Trail delivery into the log-archive account | not emulated | yes |
| ECS tasks on FARGATE + FARGATE_SPOT, healthy behind the ALB, host routing, rolling deploy | asserted | Spot interruption |
| Cross-account image pull from shared-services | works | repository policy enforcement |
| NAT, routing, security-group filtering | resources only | yes |
| Autoscaling, budgets, scan findings | resources only | yes |

The full matrix, with the reasons, is in [docs/design.md](docs/design.md#validation-matrix);
the raw spike results are in [docs/spike-floci.md](docs/spike-floci.md).

## Deploying to real AWS

`deploy.yml` stays off until the repository variable `AWS_DEPLOY_ENABLED` is `true`. Before
that: replace the placeholders in `envs/aws/`, apply the landing-zone stacks once from the
management account (`scripts/tf.sh aws <stack> ...`), set `AWS_DEV_ACCOUNT_ID`,
`AWS_PROD_ACCOUNT_ID` and `AWS_SHARED_ACCOUNT_ID` as repository variables, and create the
`dev`, `prod` (with required reviewers) and `release` environments in GitHub.

## License

MIT
