#================================================
# aws/modules/database/main-rds.tf
# RDS for MySQL (Multi-AZ). 마스터 비밀번호는 RDS 가 Secrets Manager 에 만들고 관리한다
#================================================

resource "aws_db_subnet_group" "this" {
  name       = "${local.namespace}-dbsubnet-${local.rds.name}"
  subnet_ids = var.subnet_ids

  tags = {
    Name = "${local.namespace}-dbsubnet-${local.rds.name}"
  }
}

resource "aws_security_group" "this" {
  name        = "${local.namespace}-sg-rds-${local.rds.name}"
  description = "MySQL from EKS"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${local.namespace}-sg-rds-${local.rds.name}"
  }
}

# RDS 는 밖으로 나갈 일이 없어서 egress 규칙을 두지 않는다
resource "aws_vpc_security_group_ingress_rule" "mysql" {
  for_each = var.allowed_security_group_ids

  security_group_id            = aws_security_group.this.id
  description                  = "MySQL from ${each.key}"
  ip_protocol                  = "tcp"
  from_port                    = local.rds.port
  to_port                      = local.rds.port
  referenced_security_group_id = each.value
}

resource "aws_db_parameter_group" "this" {
  name   = "${local.namespace}-dbparam-${local.rds.name}"
  family = local.rds.parameter_family

  dynamic "parameter" {
    for_each = local.parameters

    content {
      name  = parameter.key
      value = parameter.value
    }
  }

  tags = {
    Name = "${local.namespace}-dbparam-${local.rds.name}"
  }
}

resource "aws_db_instance" "this" {
  identifier = "${local.namespace}-rds-${local.rds.name}"

  engine         = local.rds.engine
  engine_version = local.rds.engine_version
  instance_class = local.rds.instance_class

  allocated_storage     = local.rds.allocated_storage
  max_allocated_storage = local.rds.max_allocated_storage
  storage_type          = local.rds.storage_type
  storage_encrypted     = true

  db_name  = local.rds.db_name
  username = local.rds.username
  port     = local.rds.port

  # 비밀번호를 Terraform 코드 · state 에 두지 않는다 (Secrets Manager 에 자동 생성 · 교체)
  manage_master_user_password = true

  multi_az               = local.rds.multi_az
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  publicly_accessible    = false
  parameter_group_name   = aws_db_parameter_group.this.name

  # 자동 백업이 켜져 있어야 binlog 가 남는다 (복제 · 시점 복구에 필요)
  backup_retention_period = local.rds.backup_retention_period
  copy_tags_to_snapshot   = true

  iam_database_authentication_enabled = true
  performance_insights_enabled        = true
  enabled_cloudwatch_logs_exports     = local.rds.cloudwatch_logs_exports
  auto_minor_version_upgrade          = true

  deletion_protection       = local.rds.deletion_protection
  skip_final_snapshot       = local.rds.skip_final_snapshot
  final_snapshot_identifier = local.rds.skip_final_snapshot ? null : "${local.namespace}-rds-${local.rds.name}-final"

  apply_immediately = true

  tags = {
    Name = "${local.namespace}-rds-${local.rds.name}"
  }
}
