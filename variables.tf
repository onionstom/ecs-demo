variable "region" {
  description = "AWS region to deploy the demo into"
  type        = string
  default     = "eu-west-1"
}

variable "name" {
  description = "Name prefix for all resources (keep it short - ALB/TG names max out at 32 chars)"
  type        = string
  default     = "ecs-demo"
}

variable "enable_waf" {
  description = "Attach a WAFv2 web ACL to the ALB"
  type        = bool
  default     = true
}

variable "domain_name" {
  description = "Existing public Route53 hosted zone to use for a friendly URL + TLS. Set to \"\" to skip DNS/ACM."
  type        = string
  default     = "tomonions.co.uk"
}

variable "subdomain" {
  description = "Record created in the hosted zone, e.g. ecs-demo -> ecs-demo.tomonions.co.uk"
  type        = string
  default     = "ecs-demo"
}
