#================================================
# aws/modules/network/locals.tf
#================================================

locals {
  namespace = var.namespace

  vpc = {
    name = "main"

    cidr_block           = var.vpc_cidr_block
    enable_dns_support   = true
    enable_dns_hostnames = true
  }

  # 3계층 서브넷. 키는 "<계층>-<AZ>" (예: public-a, private-b, db-a)
  #   public  : ALB · NAT Gateway
  #   private : EKS 노드 · 파드 (NAT로만 밖에 나감)
  #   db      : RDS (인터넷 경로 없음)
  subnet = merge(
    { for z, v in var.zones : "public-${z}" => {
      tier              = "public"
      zone              = z
      cidr_block        = v.public
      availability_zone = v.availability_zone

      # EKS Auto Mode가 인터넷용 ALB를 배치할 서브넷을 찾는 태그
      tags = { "kubernetes.io/role/elb" = "1" }
    } },
    { for z, v in var.zones : "private-${z}" => {
      tier              = "private"
      zone              = z
      cidr_block        = v.private
      availability_zone = v.availability_zone

      # 내부용 로드밸런서를 배치할 서브넷을 찾는 태그
      tags = { "kubernetes.io/role/internal-elb" = "1" }
    } },
    { for z, v in var.zones : "db-${z}" => {
      tier              = "db"
      zone              = z
      cidr_block        = v.db
      availability_zone = v.availability_zone

      tags = {}
    } },
  )

  # NAT Gateway Regional로 변경하여 AZ별 NAT Gateway를 만들지 않음
}
