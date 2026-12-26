#================================================
# aws/modules/network/main-subnet.tf
#================================================

resource "aws_subnet" "this" {
  for_each = local.subnet

  vpc_id            = aws_vpc.this.id
  cidr_block        = each.value.cidr_block
  availability_zone = each.value.availability_zone

  # 공용 서브넷도 자동 공인 IP는 주지 않는다 (ALB · NAT는 자체 공인 IP를 쓴다)
  map_public_ip_on_launch = false

  tags = merge({
    Name = "${local.namespace}-subnet-${each.key}"
  }, each.value.tags)
}

#
# 라우팅 테이블: 서브넷마다 하나
#   public  → IGW
#   private → 같은 AZ의 NAT Gateway
#   db      → 로컬만 (경로 없음)
#
resource "aws_route_table" "this" {
  for_each = local.subnet

  vpc_id = aws_vpc.this.id

  dynamic "route" {
    for_each = each.value.tier == "public" ? [1] : []

    content {
      cidr_block = "0.0.0.0/0"
      gateway_id = aws_internet_gateway.this.id
    }
  }

  dynamic "route" {
    for_each = each.value.tier == "private" ? [1] : []

    content {
      cidr_block     = "0.0.0.0/0"
      nat_gateway_id = aws_nat_gateway.regional.id
    }
  }

  tags = {
    Name = "${local.namespace}-rtb-${each.key}"
  }
}

resource "aws_route_table_association" "this" {
  for_each = local.subnet

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.this[each.key].id
}
