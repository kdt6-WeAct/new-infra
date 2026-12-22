#================================================
# aws/shared/variables.tf
#================================================

# 앱 도메인과 Route 53 Public Hosted Zone 설정
variable "dns" {
  type = object({
    domain_name    = string
    hosted_zone_id = string

    alb = optional(object({
      dns_name = string
      zone_id  = string
    }))
  })

  default = null
}