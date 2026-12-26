#================================================
# aws/modules/database/locals.tf
#================================================

locals {
  namespace = var.namespace

  rds = merge(var.rds, {
    name = "main"

    engine           = "mysql"
    port             = 3306
    storage_type     = "gp3"
    parameter_family = "mysql${join(".", slice(split(".", var.rds.engine_version), 0, 2))}"

    # 로그는 CloudWatch Logs 로 보낸다 (장애 분석 · 성능 테스트 병목 확인용)
    cloudwatch_logs_exports = ["error", "slowquery"]
  })

  # 파라미터 그룹
  #   - 한글 · 이모지 저장을 위해 utf8mb4
  #   - 시간대는 서울
  #   - binlog_format=ROW : Azure MySQL 로 복제(Data-in replication)할 때 필요
  #   - slow_query_log    : 성능 테스트 때 느린 쿼리 확인
  parameters = {
    character_set_server = "utf8mb4"
    collation_server     = "utf8mb4_0900_ai_ci"
    time_zone            = "Asia/Seoul"
    binlog_format        = "ROW"
    slow_query_log       = "1"
    long_query_time      = "1"
  }
}
