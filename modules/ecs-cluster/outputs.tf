output "cluster_arn" {
  description = "Cluster ARN."
  value       = aws_ecs_cluster.this.arn
}

output "cluster_name" {
  description = "Cluster name."
  value       = aws_ecs_cluster.this.name
}

output "alb_arn" {
  description = "Shared ALB ARN."
  value       = aws_lb.this.arn
}

output "alb_dns_name" {
  description = "Shared ALB DNS name."
  value       = aws_lb.this.dns_name
}

output "alb_security_group_id" {
  description = "ALB security group; services allow ingress from it."
  value       = aws_security_group.alb.id
}

output "listener_arn" {
  description = "Listener services attach rules to: HTTPS when a certificate is set, else HTTP."
  value       = local.https ? aws_lb_listener.https[0].arn : aws_lb_listener.http.arn
}
