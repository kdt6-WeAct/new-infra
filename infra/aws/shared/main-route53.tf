#================================================
# aws/shared/main-route53.tf
#================================================

locals {
  acm_dns_validation = var.dns == null ? null : one(
    aws_acm_certificate.app[0].domain_validation_options
  )
}

# ACM이 도메인 소유권을 확인할 수 있도록 검증용 CNAME 레코드를 등록
resource "aws_route53_record" "acm_validation" {
  count = var.dns == null ? 0 : 1

  zone_id = var.dns.hosted_zone_id
  name    = local.acm_dns_validation.resource_record_name
  type    = local.acm_dns_validation.resource_record_type
  records = [local.acm_dns_validation.resource_record_value]
  ttl     = 300
}

# ALB 정보가 입력되면 앱 도메인을 ALB로 연결하는 A Alias 레코드를 만듦
resource "aws_route53_record" "app" {
  count = try(var.dns.alb, null) == null ? 0 : 1

  zone_id = var.dns.hosted_zone_id
  name    = var.dns.domain_name
  type    = "A"

  alias {
    name                   = var.dns.alb.dns_name
    zone_id                = var.dns.alb.zone_id
    evaluate_target_health = false
  }
}