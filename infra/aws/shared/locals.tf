#================================================
# aws/shared/locals.tf
#================================================

locals {
  org       = "kdt6"
  project   = "weact"
  namespace = "${local.org}-${local.project}"
  region    = "ap-northeast-2"

  # 워크로드 목록. ECR 저장소 {namespace}-ecr-{이름} 과 1:1 로 대응한다
  apps = ["web", "was"]

  ecr = {
    # 같은 태그로 다른 이미지를 덮어쓰지 못하게 한다 (커밋 SHA 태그 = 항상 같은 이미지)
    image_tag_mutability = "IMMUTABLE"
    scan_on_push         = true

    # 실습용: 이미지가 있어도 destroy 로 저장소를 지운다
    force_delete = true

    lifecycle_policy = {
      keep_image_count = 30
    }
  }
}
