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

variable "github_sub_prefix" {
  description = <<-EOT
    Start of the OIDC token's `sub` claim for this repo. Repos using GitHub's immutable subject format
    send numeric owner/repo IDs (stops a deleted-and-recreated repo with the same name assuming the role).
    Check yours with: gh api repos/<owner>/<repo>/actions/oidc/customization/sub  (sub_claim_prefix)
    Legacy format would be "repo:<owner>/<repo>".
  EOT
  type        = string
  default     = "repo:onionstom@209916826/ecs-demo@1477772515"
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
