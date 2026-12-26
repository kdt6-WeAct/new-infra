#================================================
# aws/modules/database/outputs.tf
#================================================

output "rds" {
  value = {
    identifier = aws_db_instance.this.identifier
    endpoint   = aws_db_instance.this.address
    port       = aws_db_instance.this.port
    db_name    = aws_db_instance.this.db_name
    username   = aws_db_instance.this.username

    # 앱은 이 시크릿을 External Secrets 로 받아 쓴다
    master_user_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn

    security_group_id = aws_security_group.this.id
  }
}
