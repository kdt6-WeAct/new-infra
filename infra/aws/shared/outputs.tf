#================================================
# aws/shared/outputs.tf
#================================================

output "ecr" {
  value = {
    for app, repo in aws_ecr_repository.this : app => {
      name           = repo.name
      arn            = repo.arn
      repository_url = repo.repository_url
    }
  }
}

# DNS 검증을 완료한 앱 인증서 ARN
output "acm_certificate_arn" {
  value = one(aws_acm_certificate_validation.app[*].certificate_arn)
}