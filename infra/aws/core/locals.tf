#================================================
# aws/core/locals.tf
# 값은 이 파일에서만 바꾼다 (환경은 하나)
#================================================

locals {
  org       = "kdt6"
  project   = "weact"
  namespace = "${local.org}-${local.project}"
  region    = "ap-northeast-2"

  account_id = data.aws_caller_identity.current.account_id

  #
  # network: 10.0.0.0/16, AZ 2개 × 3계층
  #   public  /24 : ALB · NAT
  #   db      /24 : RDS
  #   private /19 : 노드 · 파드 (파드도 VPC IP 를 쓰므로 넉넉하게)
  #
  network = {
    vpc_cidr_block = "10.0.0.0/16"

    zones = {
      a = {
        availability_zone = "ap-northeast-2a"
        public            = "10.0.0.0/24"
        db                = "10.0.16.0/24"
        private           = "10.0.32.0/19"
      }
      c = {
        availability_zone = "ap-northeast-2c"
        public            = "10.0.1.0/24"
        db                = "10.0.17.0/24"
        private           = "10.0.64.0/19"
      }
    }
  }

  #
  # platform: EKS Auto Mode
  #
  eks = {
    version = "1.36"

    # kubectl 접근 권한 (계정 ID를 뺀 IAM 주체 경로)
    access = {
      # main 병합 후 apply · bootstrap-argocd 설치
      "role/${local.namespace}-iamrole-gha-apply" = {
        policy     = "AmazonEKSClusterAdminPolicy"
        namespaces = []
      }

      # dev → main PR 의 plan. bootstrap-argocd plan 이 argocd 네임스페이스의 Helm 기록(Secret)을 읽는다
      "role/${local.namespace}-iamrole-gha-plan" = {
        policy     = "AmazonEKSAdminPolicy"
        namespaces = ["argocd"]
      }

      # 로컬에서 kubectl 을 쓰는 관리자 (aws login 으로 로그인한 IAM 사용자)
      "user/kdt3" = {
        policy     = "AmazonEKSClusterAdminPolicy"
        namespaces = []
      }
    }

    # 파드가 받는 IAM 역할 (EKS Pod Identity)
    pod_identity = {
      # External Secrets Operator: RDS 마스터 시크릿과 우리 프로젝트 시크릿만 읽는다
      external-secrets = {
        namespace       = "external-secrets"
        service_account = "external-secrets"
        secret_arn_patterns = [
          "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:rds!db-*",
          "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:${local.namespace}/*",
        ]
      }
    }
  }

  #
  # database: RDS for MySQL
  #
  rds = {
    engine_version          = "8.4"
    instance_class          = "db.m7g.large"
    allocated_storage       = 20
    max_allocated_storage   = 100
    multi_az                = true
    db_name                 = "weact"
    username                = "admin"
    backup_retention_period = 7

    # 실습용: destroy 가 막히지 않게 한다 (운영이면 true / false 로 바꾼다)
    deletion_protection = false
    skip_final_snapshot = true
  }
}
