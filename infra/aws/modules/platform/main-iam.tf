#================================================
# aws/modules/platform/main-iam.tf
#================================================

#
# cluster role
#
resource "aws_iam_role" "eks_cluster" {
  name = "${local.namespace}-iamrole-${local.iamrole.eks_cluster.name}"

  assume_role_policy = local.iamrole.eks_cluster.assume_role_policy

  tags = {
    Name = "${local.namespace}-iamrole-${local.iamrole.eks_cluster.name}"
  }
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  for_each = data.aws_iam_policy.eks_cluster

  role       = aws_iam_role.eks_cluster.name
  policy_arn = each.value.arn
}

#
# node role
#
resource "aws_iam_role" "eks_node" {
  name = "${local.namespace}-iamrole-${local.iamrole.eks_node.name}"

  assume_role_policy = local.iamrole.eks_node.assume_role_policy

  tags = {
    Name = "${local.namespace}-iamrole-${local.iamrole.eks_node.name}"
  }
}

resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = data.aws_iam_policy.eks_node

  role       = aws_iam_role.eks_node.name
  policy_arn = each.value.arn
}

#
# pod identity roles (예: external-secrets 가 Secrets Manager 를 읽는다)
#
resource "aws_iam_role" "pod" {
  for_each = var.pod_identity

  name = "${local.namespace}-iamrole-pod-${each.key}"

  assume_role_policy = data.aws_iam_policy_document.pod_identity_assume_role.json

  tags = {
    Name = "${local.namespace}-iamrole-pod-${each.key}"
  }
}

resource "aws_iam_role_policy" "pod" {
  for_each = var.pod_identity

  name = "secrets-read"
  role = aws_iam_role.pod[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret",
      ]
      Resource = each.value.secret_arn_patterns
    }]
  })
}

resource "aws_eks_pod_identity_association" "this" {
  for_each = var.pod_identity

  cluster_name    = aws_eks_cluster.this.name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.pod[each.key].arn
}
