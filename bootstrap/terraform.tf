# Long-lived resources that outlive the demo stack: the ECR repo (so the image survives
# `terraform destroy` of the demo) and the GitHub Actions deploy role.
# Apply this once; the root stack is the one you bring up / tear down.
terraform {
  required_version = ">= 1.6.0"

  cloud {
    organization = "TomOnionsTesting"

    workspaces {
      name = "ECS_Demo_Bootstrap"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.name
      Layer     = "bootstrap"
      ManagedBy = "terraform"
      Repo      = var.github_repo
    }
  }
}

data "aws_caller_identity" "current" {}
