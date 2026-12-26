#================================================
# aws/modules/platform/outputs.tf
#================================================

output "eks" {
  value = {
    name     = aws_eks_cluster.this.name
    arn      = aws_eks_cluster.this.arn
    version  = aws_eks_cluster.this.version
    endpoint = aws_eks_cluster.this.endpoint

    # Auto Mode 노드도 이 보안 그룹을 쓴다 (RDS 인바운드 허용 대상)
    cluster_security_group_id = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id

    node_role_arn = aws_iam_role.eks_node.arn
  }
}

output "pod_identity" {
  value = {
    for k, r in aws_iam_role.pod : k => {
      role_arn = r.arn
    }
  }
}
