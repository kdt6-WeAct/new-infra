#================================================
# aws/global/main-iam.tf
#================================================

resource "aws_iam_role" "this" {
  for_each = local.iamrole

  name = "${local.namespace}-iamrole-${each.key}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Action = "sts:AssumeRoleWithWebIdentity"
      Effect = "Allow"

      Principal = {
        Federated = aws_iam_openid_connect_provider.this.arn
      }

      # 와일드카드 없이 정확히 일치할 때만 허용
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = each.value.aud
          "token.actions.githubusercontent.com:sub" = each.value.sub
        }
      }
    }]
  })

  tags = {
    Name = "${local.namespace}-iamrole-${each.key}"
  }
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = local.iamrole

  role       = aws_iam_role.this[each.key].name
  policy_arn = each.value.policy_arn
}
