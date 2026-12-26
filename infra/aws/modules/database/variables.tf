#================================================
# aws/modules/database/variables.tf
#================================================

variable "namespace" {
  type = string
}

variable "vpc_id" {
  type = string
}

# db 계층 서브넷 (AZ 2개 이상)
variable "subnet_ids" {
  type = list(string)
}

# 3306 접속을 허용할 보안 그룹 { 이름 = ID }. ID 는 apply 전에 알 수 없어서 이름을 키로 쓴다
variable "allowed_security_group_ids" {
  type = map(string)
}

variable "rds" {
  type = object({
    engine_version          = string
    instance_class          = string
    allocated_storage       = number
    max_allocated_storage   = number
    multi_az                = bool
    db_name                 = string
    username                = string
    backup_retention_period = number
    deletion_protection     = bool
    skip_final_snapshot     = bool
  })
}
