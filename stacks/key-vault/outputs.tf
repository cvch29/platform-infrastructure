output "name" {
  description = "Nombre (platform.keyVault.name en platform-gitops-aks)."
  value       = module.key_vault.name
}

output "id" {
  description = "ID."
  value       = module.key_vault.id
}

output "uri" {
  description = "URI."
  value       = module.key_vault.uri
}
