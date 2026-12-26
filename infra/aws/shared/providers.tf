#================================================
# aws/shared/providers.tf
# 수명이 긴 공용 리소스 (ECR). core 를 지웠다 만들어도 이미지는 남는다
#================================================

terraform {
  required_version = ">= 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # bucket은 계정 ID가 들어가서 init 때 -backend-config로 넘긴다
  backend "s3" {
    key          = "aws/shared/terraform.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Organization = local.org
      Project      = local.project
      ManagedBy    = "Terraform"
    }
  }
}
