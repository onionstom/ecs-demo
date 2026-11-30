output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "github_deploy_role_arn" {
  description = "Set this as the AWS_DEPLOY_ROLE_ARN repository variable in GitHub (Settings > Secrets and variables > Actions > Variables)"
  value       = aws_iam_role.github_deploy.arn
}
