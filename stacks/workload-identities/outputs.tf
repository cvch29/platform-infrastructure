output "client_ids" {
  description = "Client ID de cada servicio (platform.keyVault.clientId en platform-gitops-aks/envs/<ambiente>/<servicio>/values.yaml)."
  value       = { for k, w in module.workload : k => w.client_id }
}

output "principal_ids" {
  description = "Object ID de cada servicio."
  value       = { for k, w in module.workload : k => w.principal_id }
}
