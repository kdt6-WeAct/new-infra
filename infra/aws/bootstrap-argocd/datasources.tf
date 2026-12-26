#================================================
# aws/bootstrap-argocd/datasources.tf
#================================================

data "aws_eks_cluster" "this" {
  name = local.eks.name
}
