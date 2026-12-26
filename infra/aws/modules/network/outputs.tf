#================================================
# aws/modules/network/outputs.tf
#================================================

output "vpc" {
  value = {
    id         = aws_vpc.this.id
    cidr_block = aws_vpc.this.cidr_block
  }
}

# 키: public-a, private-a, db-a ...
output "subnet" {
  value = {
    for k, s in aws_subnet.this : k => {
      id         = s.id
      cidr_block = s.cidr_block
    }
  }
}

# 계층별 서브넷 ID 목록 (EKS · RDS 서브넷 그룹 입력용)
output "subnet_ids" {
  value = {
    for tier in ["public", "private", "db"] : tier => [
      for k, v in local.subnet : aws_subnet.this[k].id if v.tier == tier
    ]
  }
}

output "natgw" {
  value = {
    regional = {
      id = aws_nat_gateway.regional.id
    }
  }
}