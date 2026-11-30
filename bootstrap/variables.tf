variable "region" {
  description = "Must match the demo stack's region"
  type        = string
  default     = "eu-west-1"
}

variable "name" {
  description = "Must match the demo stack's name (used for the ECR repo and to scope the ECS deploy permission)"
  type        = string
  default     = "ecs-demo"
}

variable "github_repo" {
  description = "owner/repo allowed to assume the deploy role"
  type        = string
  default     = "onionstom/ecs-demo"
}

variable "github_branch" {
  description = "Only workflows running on this branch can deploy"
  type        = string
  default     = "main"
}

variable "create_github_oidc_provider" {
  description = "An AWS account can only have one GitHub OIDC provider. Set false if it already exists."
  type        = bool
  default     = true
}
