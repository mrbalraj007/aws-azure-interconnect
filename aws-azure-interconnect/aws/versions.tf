terraform {
  required_version = ">= 1.15.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

# Compute target role ARN from account ID and role name if not explicitly provided
locals {
  target_role_arn = coalesce(var.target_role_arn, "arn:aws:iam::${var.target_account_id}:role/${var.target_role_name}")
}

# Master account provider (uses configured credentials from ~/.aws/credentials, aws sso login, or env vars)
provider "aws" {
  alias  = "master"
  region = var.aws_region

  default_tags {
    tags = var.tags
  }
}

# Target account provider (assumes role in target account 774133226694)
provider "aws" {
  alias  = "target"
  region = var.aws_region

  assume_role {
    role_arn     = local.target_role_arn
    session_name = var.target_role_session_name
  }

  default_tags {
    tags = var.tags
  }
}
