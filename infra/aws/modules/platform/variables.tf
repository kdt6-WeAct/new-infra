#================================================
# aws/modules/platform/variables.tf
#================================================

variable "namespace" {
  type = string
}

variable "eks_version" {
  type = string
}

# 노드 · 파드가 놓일 서브넷 (private)
variable "eks_subnet_ids" {
  type = list(string)
}

# kubectl 접근 권한. 키는 계정 ID를 뺀 IAM 주체 경로 (예: "user/swb", "role/kdt6-weact-iamrole-gha-apply")
#   policy     : EKS 접근 정책 이름 (AmazonEKSClusterAdminPolicy, AmazonEKSAdminPolicy, AmazonEKSViewPolicy ...)
#   namespaces : 비어 있으면 클러스터 전체, 값이 있으면 그 네임스페이스만
variable "eks_access" {
  type = map(object({
    policy     = string
    namespaces = list(string)
  }))
}

# 파드가 IAM 역할을 받는 연결 (EKS Pod Identity)
#   키는 역할 이름 접미사. secret_arn_patterns 는 읽을 수 있는 Secrets Manager ARN 패턴
variable "pod_identity" {
  type = map(object({
    namespace           = string
    service_account     = string
    secret_arn_patterns = list(string)
  }))
  default = {}
}
