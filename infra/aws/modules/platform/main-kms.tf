#================================================
# aws/modules/platform/main-kms.tf
# 쿠버네티스 Secret 을 etcd 에 저장할 때 암호화하는 키
#================================================

resource "aws_kms_key" "eks" {
  description = "${local.namespace} eks secrets encryption"

  deletion_window_in_days = local.kms.deletion_window_in_days
  enable_key_rotation     = local.kms.enable_key_rotation

  tags = {
    Name = "${local.namespace}-kms-${local.kms.name}"
  }
}

resource "aws_kms_alias" "eks" {
  name          = "alias/${local.namespace}-kms-${local.kms.name}"
  target_key_id = aws_kms_key.eks.key_id
}
