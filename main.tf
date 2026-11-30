module "ecs_web_app" {
  source = "./modules/ecs_web_app"

  name = var.name

  # Networking
  vpc_cidr = "10.20.0.0/16"
  az_count = 2

  # Container / service
  container_image = "public.ecr.aws/nginx/nginx:stable-alpine"
  container_port  = 80
  task_cpu        = 256
  task_memory     = 512
  desired_count   = 2
  min_capacity    = 2
  max_capacity    = 4

  # WAF
  enable_waf              = var.enable_waf
  waf_rate_limit          = 100
  waf_rate_window_seconds = 60

  # DNS / TLS - leave domain_name empty to skip Route53 + ACM and serve plain HTTP on the ALB
  domain_name = var.domain_name
  subdomain   = var.subdomain
}
