#================================================
# aws/global/outputs.tf
# GitHub 시크릿에 넣을 값
#================================================

output "iamrole" {
  value = {
    for k, v in aws_iam_role.this : k => { arn = v.arn }
  }
}
