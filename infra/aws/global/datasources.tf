#================================================
# aws/global/datasources.tf
#================================================

data "aws_iam_policy" "readonly_access" {
  name = "ReadOnlyAccess"
}

data "aws_iam_policy" "admin_access" {
  name = "AdministratorAccess"
}
