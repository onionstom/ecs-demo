terraform {
  required_version = ">= 1.6.0"

  cloud {
    organization = "TomOnionsTesting"

    workspaces {
      name = "ECS_Demo"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
