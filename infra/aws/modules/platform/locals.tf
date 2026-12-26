#================================================
# aws/modules/platform/locals.tf
#================================================

locals {
  namespace = var.namespace

  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region

  eks = {
    name = "main"

    version    = var.eks_version
    subnet_ids = var.eks_subnet_ids

    # CI(GitHub 호스트 러너)가 bootstrap-argocd에서 API에 접속해야 해서 공개 엔드포인트를 켠다
    endpoint_public_access  = true
    endpoint_private_access = true

    # 표준 지원이 끝난 버전을 계속 쓸 때 붙는 연장 지원 요금을 피한다
    upgrade_support_type = "STANDARD"

    # Auto Mode: 노드 생성 · 확장 · 축소를 EKS가 맡는다 (Karpenter 내장)
    compute_config = {
      node_pools = ["general-purpose", "system"]
    }

    access_config = {
      authentication_mode = "API"

      # 클러스터를 만든 주체에게 자동으로 관리자를 주지 않는다. 관리자는 eks_access 로만 지정한다
      bootstrap_cluster_creator_admin_permissions = false
    }

    # 로그는 control plane 감사용으로 api · audit · authenticator 만 남긴다
    enabled_cluster_log_types = ["api", "audit", "authenticator"]
  }

  # 접근 항목: 주체 경로 → ARN
  eks_access = {
    for p, v in var.eks_access : p => {
      principal_arn = "arn:aws:iam::${local.account_id}:${p}"
      policy_arn    = "arn:aws:eks::aws:cluster-access-policy/${v.policy}"
      namespaces    = v.namespaces
    }
  }

  kms = {
    name = "eks-secrets"

    deletion_window_in_days = 7
    enable_key_rotation     = true
  }

  iamrole = {
    eks_cluster = {
      name = "eks-cluster"

      assume_role_policy = data.aws_iam_policy_document.eks_cluster_assume_role.json
      policy_arns        = [for p in data.aws_iam_policy.eks_cluster : p.arn]
    }

    eks_node = {
      name = "eks-node"

      assume_role_policy = data.aws_iam_policy_document.eks_node_assume_role.json
      policy_arns        = [for p in data.aws_iam_policy.eks_node : p.arn]
    }
  }
}
