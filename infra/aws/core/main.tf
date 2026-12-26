#================================================
# aws/core/main.tf
# network → platform(EKS) → database(RDS) 순서로 연결된다
#================================================

module "network" {
  source = "../modules/network"

  namespace      = local.namespace
  vpc_cidr_block = local.network.vpc_cidr_block
  zones          = local.network.zones
}

module "platform" {
  source = "../modules/platform"

  namespace      = local.namespace
  eks_version    = local.eks.version
  eks_subnet_ids = module.network.subnet_ids.private
  eks_access     = local.eks.access
  pod_identity   = local.eks.pod_identity
}

module "database" {
  source = "../modules/database"

  namespace  = local.namespace
  vpc_id     = module.network.vpc.id
  subnet_ids = module.network.subnet_ids.db

  # EKS 노드(클러스터 보안 그룹)에서만 3306 접속 허용
  allowed_security_group_ids = { eks = module.platform.eks.cluster_security_group_id }

  rds = local.rds
}
