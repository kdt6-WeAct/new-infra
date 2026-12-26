#================================================
# aws/core/outputs.tf
#================================================

output "network" {
  value = module.network
}

output "eks" {
  value = module.platform.eks
}

output "pod_identity" {
  value = module.platform.pod_identity
}

output "rds" {
  value = module.database.rds
}
