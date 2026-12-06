# ecs-service

Fargate service behind the shared ALB: on-demand base plus a FARGATE_SPOT share (ADR-0005), secrets injected with `valueFrom` and readable by the execution role only for the given ARNs, CPU/memory target tracking, rollback circuit breaker, read-only root filesystem.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_appautoscaling_policy.cpu](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy) | resource |
| [aws_appautoscaling_policy.memory](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy) | resource |
| [aws_appautoscaling_target.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target) | resource |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_ecs_service.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_task_definition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |
| [aws_iam_role.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.task](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.execution_secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.task](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_lb_listener_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule) | resource |
| [aws_lb_target_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_security_group.task](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.from_alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| alb\_security\_group\_id | Security group of the shared ALB; only it may reach the tasks. | `string` | n/a | yes |
| cluster\_arn | ECS cluster ARN. | `string` | n/a | yes |
| cluster\_name | ECS cluster name (for the autoscaling resource ID). | `string` | n/a | yes |
| image | Container image, ideally pinned by tag or digest. | `string` | n/a | yes |
| listener\_arn | Listener of the shared ALB to attach the routing rule to. | `string` | n/a | yes |
| listener\_rule\_priority | Rule priority on the shared listener; unique per listener. | `number` | n/a | yes |
| name | Service name; also names the task family, roles, log group and target group. | `string` | n/a | yes |
| subnet\_ids | Private subnets for the tasks. | `list(string)` | n/a | yes |
| vpc\_id | VPC of the tasks and target group. | `string` | n/a | yes |
| architecture | ARM64 (Graviton, cheaper) or X86\_64. | `string` | `"ARM64"` | no |
| autoscaling | Target tracking on CPU and memory. | ```object({ min_capacity = number max_capacity = number cpu_target = optional(number, 60) memory_target = optional(number) })``` | ```{ "max_capacity": 6, "min_capacity": 2 }``` | no |
| capacity | On-demand base and FARGATE:FARGATE\_SPOT weights. Base tasks are always on-demand. | ```object({ on_demand_base = optional(number, 1) on_demand_weight = optional(number, 1) spot_weight = optional(number, 3) })``` | `{}` | no |
| container\_port | Port the container listens on. | `number` | `8080` | no |
| cpu | Task CPU units. | `number` | `256` | no |
| deregistration\_delay\_seconds | Connection draining on the target group. Below the Spot notice. | `number` | `30` | no |
| desired\_count | Initial task count. Autoscaling owns it afterwards. | `number` | `2` | no |
| environment | Plain environment variables. | `map(string)` | `{}` | no |
| health\_check\_path | Target group health check path. | `string` | `"/healthz"` | no |
| host\_headers | Route requests with these Host headers to the service. | `list(string)` | `[]` | no |
| log\_retention\_days | CloudWatch Logs retention. | `number` | `30` | no |
| memory | Task memory (MiB). | `number` | `512` | no |
| path\_patterns | Route requests with these paths to the service. | `list(string)` | `[]` | no |
| readonly\_root\_filesystem | Mount the container root filesystem read-only. | `bool` | `true` | no |
| secrets | Secrets injected as environment variables at start: name => Secrets Manager or SSM parameter ARN. The execution role can read exactly these. | `map(string)` | `{}` | no |
| secrets\_kms\_key\_arns | Customer-managed KMS keys that encrypt the secrets, if any. | `list(string)` | `[]` | no |
| stop\_timeout\_seconds | Grace period after SIGTERM. Below the two-minute Spot notice. | `number` | `30` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |
| task\_role\_policy\_json | IAM policy for the application itself (the task role). No permissions when null. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| execution\_role\_arn | Role the ECS agent uses (image pull, logs, secrets). |
| log\_group\_name | Application log group. |
| security\_group\_id | Task security group. |
| service\_name | ECS service name. |
| target\_group\_arn | Target group behind the shared ALB. |
| task\_definition\_arn | Current task definition revision. |
| task\_role\_arn | Role the application runs as. |
<!-- END_TF_DOCS -->
