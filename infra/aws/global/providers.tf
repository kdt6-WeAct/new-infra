#================================================
# aws/global/providers.tf
# 로컬 전용: aws login 으로 한 번 apply (CI 대상 아님)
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
    key          = "aws/global/terraform.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Project = local.project
    }
  }
}
