# network

VPC over two or three AZs with public /24 and private /20 subnets, NAT in `none`, `single` or `per_az` mode, per-AZ private route tables, VPC flow logs and a locked default security group.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudwatch_log_group.flow_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_default_security_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/default_security_group) | resource |
| [aws_eip.nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_flow_log.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/flow_log) | resource |
| [aws_iam_role.flow_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.flow_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_internet_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway) | resource |
| [aws_nat_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway) | resource |
| [aws_route.private_nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) | resource |
| [aws_route.public_internet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) | resource |
| [aws_route_table.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table_association.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_route_table_association.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_subnet.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_subnet.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_vpc.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| cidr\_block | VPC CIDR. A /16 leaves room for three /24 public and three /20 private subnets. | `string` | n/a | yes |
| name | Name prefix for network resources. | `string` | n/a | yes |
| availability\_zones | Explicit AZ names. When empty, the first az\_count available zones are used. | `list(string)` | `[]` | no |
| az\_count | Number of availability zones to span. | `number` | `2` | no |
| flow\_logs\_retention\_days | VPC flow logs to CloudWatch Logs, kept this many days. 0 disables flow logs. | `number` | `30` | no |
| nat\_mode | none: no egress from private subnets. single: one NAT gateway (cheap, one AZ is a single point of failure). per\_az: one per AZ (production). | `string` | `"single"` | no |
| tags | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| availability\_zones | AZs in use. |
| nat\_gateway\_ids | NAT gateway IDs. |
| private\_subnet\_ids | Private subnet IDs, one per AZ. |
| public\_subnet\_ids | Public subnet IDs, one per AZ. |
| vpc\_cidr\_block | VPC CIDR. |
| vpc\_id | VPC ID. |
<!-- END_TF_DOCS -->
