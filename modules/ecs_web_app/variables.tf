# General

variable "name" {
  description = "Name prefix for all resources"
  type        = string

  validation {
    condition     = length(var.name) <= 20 && can(regex("^[a-z0-9-]+$", var.name))
    error_message = "name must be <= 20 chars, lowercase alphanumerics and hyphens (ALB/TG names are capped at 32)."
  }
}

# Networking

variable "vpc_cidr" {
  description = "CIDR block for the demo VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "az_count" {
  description = "Number of AZs to spread subnets/tasks across"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2
    error_message = "An ALB needs subnets in at least 2 AZs."
  }
}

# ECS

variable "container_image" {
  description = "Full image reference for the service, e.g. <account>.dkr.ecr.<region>.amazonaws.com/ecs-demo:latest"
  type        = string
}

variable "container_port" {
  description = "Port the container listens on"
  type        = number
  default     = 80
}

variable "task_cpu" {
  description = "Fargate task CPU units (256 = 0.25 vCPU)"
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Fargate task memory (MiB)"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Initial number of tasks"
  type        = number
  default     = 2
}

variable "min_capacity" {
  description = "Autoscaling minimum tasks"
  type        = number
  default     = 2
}

variable "max_capacity" {
  description = "Autoscaling maximum tasks"
  type        = number
  default     = 4
}

variable "cpu_target_percent" {
  description = "Average service CPU % that target tracking aims for"
  type        = number
  default     = 60
}

variable "log_retention_days" {
  description = "CloudWatch log retention for app and WAF logs"
  type        = number
  default     = 7
}

# WAF

variable "enable_waf" {
  description = "Attach a WAFv2 web ACL to the ALB"
  type        = bool
  default     = true
}

variable "waf_rate_limit" {
  description = "Requests per IP per evaluation window before the rate rule blocks (min 10)"
  type        = number
  default     = 100
}

variable "waf_rate_window_seconds" {
  description = "Rate-based rule evaluation window: 60, 120, 300 or 600"
  type        = number
  default     = 60

  validation {
    condition     = contains([60, 120, 300, 600], var.waf_rate_window_seconds)
    error_message = "waf_rate_window_seconds must be one of 60, 120, 300, 600."
  }
}

# DNS / TLS

variable "domain_name" {
  description = "Existing public Route53 hosted zone. Empty string disables DNS + ACM + HTTPS."
  type        = string
  default     = ""
}

variable "subdomain" {
  description = "Record name created in the hosted zone"
  type        = string
  default     = "ecs-demo"
}
