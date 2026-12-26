#================================================
# aws/bootstrap-argocd/locals.tf
#================================================

locals {
  org       = "kdt6"
  project   = "weact"
  namespace = "${local.org}-${local.project}"
  region    = "ap-northeast-2"

  # core/platform 이 만든 클러스터 이름과 같은 규칙
  eks = {
    name = "${local.namespace}-eks-main"
  }

  argocd = {
    namespace  = "argocd"
    repository = "https://argoproj.github.io/argo-helm"

    # Argo CD 본체
    server = {
      name    = "argocd"
      chart   = "argo-cd"
      version = "10.20.12" # Argo CD v3.6.6
      values  = "${path.module}/values/argo-cd.yaml"
    }

    # root Application 하나. k8s/argocd/ 의 Application 들을 동기화한다 (App of Apps)
    apps = {
      name    = "argocd-apps"
      chart   = "argocd-apps"
      version = "2.0.9"
      values  = "${path.module}/values/argocd-apps.yaml"
    }
  }
}
