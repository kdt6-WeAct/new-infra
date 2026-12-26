#================================================
# aws/modules/platform/main-eks.tf
# EKS Auto Mode: 노드 · 로드밸런서(ALB) · EBS · 네트워크(VPC CNI · CoreDNS · kube-proxy)를 EKS가 관리한다
#================================================

resource "aws_eks_cluster" "this" {
  name = "${local.namespace}-eks-${local.eks.name}"

  version  = local.eks.version
  role_arn = aws_iam_role.eks_cluster.arn

  # Auto Mode는 VPC CNI · kube-proxy · CoreDNS를 노드에 내장하므로 기본 애드온을 설치하지 않는다
  bootstrap_self_managed_addons = false

  enabled_cluster_log_types = local.eks.enabled_cluster_log_types

  vpc_config {
    subnet_ids              = local.eks.subnet_ids
    endpoint_public_access  = local.eks.endpoint_public_access
    endpoint_private_access = local.eks.endpoint_private_access
  }

  access_config {
    authentication_mode                         = local.eks.access_config.authentication_mode
    bootstrap_cluster_creator_admin_permissions = local.eks.access_config.bootstrap_cluster_creator_admin_permissions
  }

  encryption_config {
    resources = ["secrets"]

    provider {
      key_arn = aws_kms_key.eks.arn
    }
  }

  #
  # Auto Mode: compute · elastic_load_balancing · block_storage는 함께 활성화한다
  #
  compute_config {
    enabled       = true
    node_pools    = local.eks.compute_config.node_pools
    node_role_arn = aws_iam_role.eks_node.arn
  }

  kubernetes_network_config {
    elastic_load_balancing {
      enabled = true
    }
  }

  storage_config {
    block_storage {
      enabled = true
    }
  }

  upgrade_policy {
    support_type = local.eks.upgrade_support_type
  }

  tags = {
    Name = "${local.namespace}-eks-${local.eks.name}"
  }

  # 역할의 정책이 먼저 연결되어 있어야 클러스터 생성 · 삭제 중에 권한이 유지된다
  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster,
    aws_iam_role_policy_attachment.eks_node,
  ]
}

#
# kubectl 접근 (사람 · CI 역할)
#
resource "aws_eks_access_entry" "this" {
  for_each = local.eks_access

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
}

resource "aws_eks_access_policy_association" "this" {
  for_each = local.eks_access

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_eks_access_entry.this[each.key].principal_arn
  policy_arn    = each.value.policy_arn

  access_scope {
    type       = length(each.value.namespaces) == 0 ? "cluster" : "namespace"
    namespaces = length(each.value.namespaces) == 0 ? null : each.value.namespaces
  }
}
