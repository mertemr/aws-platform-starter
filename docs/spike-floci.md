# Floci spike results

Date: 2026-12-06. Floci `floci/floci:2.6.0` (image digest
`sha256:8e4febf54c41f18b68d7970e81143fea68ed5f50c54688fae0f23a122587a7b5`),
Terraform 1.15.9, `hashicorp/aws` `~> 6.0`, AWS CLI v2.

The spike used throwaway Terraform outside this repository. Its purpose was to
find out which parts of the target design Floci can really exercise before any
module is written.

## Floci configuration used

```text
docker run floci/floci:2.6.0
  -p 127.0.0.1:4566:4566          # AWS API
  -p 127.0.0.1:18080:80           # ALB listener port 80, published to the host
  -v /var/run/docker.sock:/var/run/docker.sock
  --network floci-spike           # user-defined network
  FLOCI_SERVICES_DOCKER_NETWORK=floci-spike
  FLOCI_SERVICES_IAM_ENFORCEMENT_ENABLED=true
  FLOCI_SERVICES_ORGANIZATIONS_SCP_ENFORCEMENT_ENABLED=true
```

IAM and SCP enforcement are opt-in in Floci. They were on for the whole spike.

## Results

| # | Area | Result | Evidence |
|---|------|--------|----------|
| 1 | Organizations: org, nested OUs, 2 accounts, SCP create + attach | Works | Apply clean, second plan `No changes`. |
| 2 | SCP enforcement | Works | As the member account root: `organizations:LeaveOrganization`, `ssm:PutParameter` in `eu-central-1`, `cloudtrail:StopLogging` all return `AccessDeniedException ... User is not authorized to perform: <action>`. The same `ssm:PutParameter` in `us-east-1` succeeds. |
| 3 | IAM Identity Center: permission set, managed policy, Identity Store group, account assignment | Works (control plane) | `ListAccountAssignments` returns the GROUP assignment. No sign-in or portal flow exists to test. |
| 4 | Cross-account access | Works | `AssumeRole` into `OrganizationAccountAccessRole` of a new account returns credentials for that account; resources created with them are invisible to the management account. |
| 5 | IAM identity-policy enforcement | Works | A role with only `ReadOnlyAccess` can list S3 and SSM, and `ssm:PutParameter` returns `AccessDeniedException`. |
| 6 | VPC, subnets, IGW, EIP, NAT gateway, security groups | Partial | Created and stable in plan. No packet routing: NAT and route tables are control plane only. Security groups do not filter unless Floci's nftables enforcement is turned on (not tested). |
| 7 | ECR create, login, push | Works | `docker push 000000000000.dkr.ecr.us-east-1.localhost:4566/spike-app:1` succeeds. Backed by a real `registry:2` container. |
| 8 | ECR scan on push | Partial | Flag is stored; `imageScanStatus` is `None`. No findings are produced. |
| 9 | ECS cluster with `FARGATE` + `FARGATE_SPOT` capacity providers | Works | Service with strategy `FARGATE base=1 weight=1`, `FARGATE_SPOT weight=3`, desired 3: tasks report `FARGATE, FARGATE_SPOT, FARGATE_SPOT`. All three run as real Docker containers. Spot interruption is not simulated. |
| 10 | Secrets injection with `valueFrom` (Secrets Manager + SSM SecureString) | Works | Inside the task: `secret_len=12 param=from-ssm`. |
| 11 | ALB + target group (`ip`) + listener, ECS registers targets | Works | `DescribeTargetHealth`: 3 targets `healthy`. `curl localhost:18080/health` returns `200 ok` through the ALB. |
| 12 | ALB with a close-delimited HTTP response (busybox CGI, no `Content-Length`) | Fails | `502 Bad gateway` through the ALB, `200` inside the container. The example app must send `Content-Length` or chunked responses. |
| 13 | Application Auto Scaling target + target-tracking policy | Partial | Registered and readable. No CloudWatch metrics drive scaling, so a scale-out never happens. |
| 14 | CloudWatch Logs (`awslogs` driver) | Works | One log stream per task. |
| 15 | S3 backend with `use_lockfile = true` | Works | State written to the bucket. A second run during an apply fails with `Error acquiring the state lock ... PreconditionFailed`. |
| 16 | S3 Object Lock (COMPLIANCE, default retention) | Works | New object gets `COMPLIANCE` retention; `DeleteObject` on the version returns `AccessDenied: Object is protected by COMPLIANCE retention`. |
| 17 | Organization CloudTrail to KMS-encrypted Object Lock bucket | Works | `IsLogging: true`; a `.json.gz` log file is delivered under `AWSLogs/<account>/CloudTrail/...`. Log-file validation digests and cross-account aggregation were not checked. |
| 18 | Budgets with tag cost filter and notification | Partial | Created and stable. `CalculatedSpend` is `0`; no notification is ever sent. Needs explicit `account_id` (see below). |
| 19 | GitHub OIDC provider + role with `sub`/`aud` conditions | Partial | Created. A forged token is rejected with `InvalidIdentityToken: Couldn't retrieve verification key from your identity provider`. The positive path needs a real GitHub-signed token; Floci fetches the issuer's JWKS over HTTPS, so this can be proven inside GitHub Actions only. |
| 20 | `terraform destroy` | Works, with AWS-like refusals | ECS/ALB/VPC stack destroys cleanly. OU delete fails with `OrganizationalUnitNotEmptyException` because closed accounts stay in the OU as `SUSPENDED`, as on AWS. The Object Lock bucket cannot be emptied, as on AWS. |

## Errors worth remembering

- Budgets without an account ID, when the provider uses `skip_requesting_account_id`:
  `InvalidParameterException: AccountId must be a 12 digit account ID.`
  Fix: pass `account_id` from `aws_caller_identity`.
- Piping `terraform apply` into `head` kills Terraform with SIGPIPE half way. Write logs to a file.
- `DescribeEffectivePolicy` does not accept `SERVICE_CONTROL_POLICY`. This matches AWS.

## Consequences for the design

- Organizations, SCPs, Identity Center, cross-account roles, IAM enforcement, ECS with Fargate Spot,
  ALB, secrets, ECR push, Object Lock, CloudTrail delivery and the S3 backend all run locally.
  Nothing in the target scope has to be cut.
- The CI integration job runs Floci with IAM and SCP enforcement on, so it can assert that
  guardrails deny, not only that resources exist.
- NAT, routing, security-group filtering, Spot interruption, autoscaling, budget alerts, image
  scan findings and the Identity Center sign-in stay "needs real AWS".
- One ALB per listener port locally: all ALBs share Floci's address. One shared ALB per
  environment with host-based rules fits this, and is the cheaper design on AWS too.
- Ephemeral teardown: CI throws the Floci container away instead of destroying the landing zone,
  because closed accounts and Object Lock refuse deletion by design.

## Update: Floci 2.7.0 (2026-12-23)

Image digest `sha256:a1e100040c3930a17ac3cf475a26688bd9c11b87ddfed37a3064259312338687`. The
results above are from 2.6.0 and are kept as they were. What changed for this repository:

- **`aws:SecureTransport` is evaluated.** With IAM enforcement on, a bucket policy that denies
  requests without TLS now refuses plain HTTP: `AccessDenied ... with an explicit deny in a
  resource-based policy`. 2.6.0 ignored the condition. The release notes do not call this out;
  Floci's `docs/services/iam.md` at 2.7.0 describes it and says to call Floci over HTTPS.
- **TLS works for everything the repository uses.** `FLOCI_TLS_ENABLED=true` serves HTTPS and
  HTTP on port 4566. Terraform, the S3 backend and the AWS CLI accept it with `AWS_CA_BUNDLE`
  set to the PEM from `/_floci/ca.pem`. `docker push` works with both the classic and the
  containerd image store. See [ADR-0011](adr/0011-floci-over-tls.md).
- **`s3control` must be in the `endpoints` block** of any stack with a bucket: the AWS provider
  reads bucket tags through the S3 Control API. Without it the call goes to
  `<account>.s3-control.us-east-1.amazonaws.com`.
- Organization trail delivery to a bucket in another account still fails with
  `The specified bucket does not exist`.
