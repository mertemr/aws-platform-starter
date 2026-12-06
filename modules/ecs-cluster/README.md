# ecs-cluster

ECS cluster with the FARGATE and FARGATE_SPOT capacity providers and a shared, internet-facing ALB per environment (HTTPS with redirect when given a certificate). Services attach their own target groups and listener rules (ADR-0009).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ecs_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster) | resource |
| [aws_ecs_cluster_capacity_providers.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster_capacity_providers) | resource |
| [aws_lb.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) | resource |
| [aws_lb_listener.http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_lb_listener.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_security_group.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.to_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Cluster and load balancer name. | `string` | n/a | yes |
| public\_subnet\_ids | Subnets for the internet-facing load balancer, one per AZ. | `list(string)` | n/a | yes |
| vpc\_id | VPC for the load balancer security group. | `string` | n/a | yes |
| access\_logs\_bucket | S3 bucket for ALB access logs. Disabled when null. | `string` | `null` | no |
| certificate\_arn | ACM certificate for HTTPS. When null the ALB serves plain HTTP (local emulator only). | `string` | `null` | no |
| container\_insights | Container Insights level: disabled, enabled or enhanced. | `string` | `"enabled"` | no |
| default\_capacity\_provider\_strategy | Strategy for services that do not set their own. | ```list(object({ capacity_provider = string base = optional(number, 0) weight = number }))``` | ```[ { "base": 1, "capacity_provider": "FARGATE", "weight": 1 }, { "capacity_provider": "FARGATE_SPOT", "weight": 3 } ]``` | no |
| deletion\_protection | Protect the load balancer from deletion. | `bool` | `true` | no |
| ingress\_cidr\_blocks | Who may reach the load balancer. | `list(string)` | ```[ "0.0.0.0/0" ]``` | no |
| ssl\_policy | TLS policy for the HTTPS listener. | `string` | `"ELBSecurityPolicy-TLS13-1-2-2021-06"` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| alb\_arn | Shared ALB ARN. |
| alb\_dns\_name | Shared ALB DNS name. |
| alb\_security\_group\_id | ALB security group; services allow ingress from it. |
| cluster\_arn | Cluster ARN. |
| cluster\_name | Cluster name. |
| listener\_arn | Listener services attach rules to: HTTPS when a certificate is set, else HTTP. |
<!-- END_TF_DOCS -->
