output "app_url" {
  description = "URL to hit the demo app"
  value       = local.enable_dns ? "https://${local.fqdn}" : "http://${aws_lb.this.dns_name}"
}

output "alb_dns_name" {
  value = aws_lb.this.dns_name
}

output "alb_arn" {
  value = aws_lb.this.arn
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "cluster_name" {
  value = aws_ecs_cluster.this.name
}

output "service_name" {
  value = aws_ecs_service.app.name
}

output "web_acl_name" {
  value = var.enable_waf ? aws_wafv2_web_acl.this[0].name : null
}

output "app_log_group" {
  value = aws_cloudwatch_log_group.app.name
}

output "waf_log_group" {
  value = var.enable_waf ? aws_cloudwatch_log_group.waf[0].name : null
}
