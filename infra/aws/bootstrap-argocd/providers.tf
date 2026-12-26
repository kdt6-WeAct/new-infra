#================================================
# aws/bootstrap-argocd/providers.tf
# core 의 EKS 에 Argo CD 를 설치한다. 이후 애드온 · 워크로드 배포는 Git(k8s/argocd/)으로 한다
#================================================

terraform {
  required_version = ">= 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  # bucket은 계정 ID가 들어가서 init 때 -backend-config로 넘긴다
  backend "s3" {
    key          = "aws/bootstrap-argocd/terraform.tfstate"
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

# core 가 만든 클러스터에 접속한다. 인증 토큰은 실행할 때마다 AWS CLI 로 발급한다
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.this.name, "--region", local.region]
    }
  }
}
