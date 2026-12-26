#================================================
# aws/modules/network/main-natgw.tf
#================================================

resource "aws_nat_gateway" "regional" {
  vpc_id            = aws_vpc.this.id
  availability_mode = "regional"
  connectivity_type = "public"

  tags = {
    Name = "${local.namespace}-natgw-regional"
  }

  depends_on = [aws_internet_gateway.this]
}