#================================================
# aws/shared/main-acm.tf
#================================================

# 앱 도메인에 사용할 ACM 인증서를 DNS 검증 방식으로 요청
resource "aws_acm_certificate" "app" {
  count = var.dns == null ? 0 : 1

  domain_name       = var.dns.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# ACM이 Route 53의 검증용 CNAME을 확인하고 인증서를 발급할 때까지 기다림
resource "aws_acm_certificate_validation" "app" {
  count = var.dns == null ? 0 : 1

  certificate_arn         = aws_acm_certificate.app[count.index].arn
  validation_record_fqdns = [aws_route53_record.acm_validation[count.index].fqdn]
}