#================================================
# aws/bootstrap-argocd/main-argocd.tf
#================================================

resource "helm_release" "argocd" {
  name             = local.argocd.server.name
  namespace        = local.argocd.namespace
  create_namespace = true

  repository = local.argocd.repository
  chart      = local.argocd.server.chart
  version    = local.argocd.server.version

  values = [file(local.argocd.server.values)]

  # 파드가 생기면 Auto Mode 가 노드를 만들기 때문에 준비까지 시간이 걸린다
  timeout = 600
}

resource "helm_release" "argocd_apps" {
  name      = local.argocd.apps.name
  namespace = local.argocd.namespace

  repository = local.argocd.repository
  chart      = local.argocd.apps.chart
  version    = local.argocd.apps.version

  values = [file(local.argocd.apps.values)]

  # Application CRD 는 Argo CD 설치로 생기므로 그 다음에 설치한다 (삭제는 반대 순서)
  depends_on = [helm_release.argocd]
}
