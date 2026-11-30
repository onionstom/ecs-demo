output "app_url" {
  description = "URL to hit the demo app"
  value       = module.ecs_web_app.app_url
}

output "alb_dns_name" {
  description = "Raw ALB DNS name"
  value       = module.ecs_web_app.alb_dns_name
}

output "cluster_name" {
  value = module.ecs_web_app.cluster_name
}

output "service_name" {
  value = module.ecs_web_app.service_name
}

output "web_acl_name" {
  value = module.ecs_web_app.web_acl_name
}

output "app_log_group" {
  value = module.ecs_web_app.app_log_group
}

output "waf_log_group" {
  value = module.ecs_web_app.waf_log_group
}
