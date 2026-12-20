output "id" {
  description = "ID del AKS."
  value       = module.aks.id
}

output "name" {
  description = "Nombre."
  value       = module.aks.name
}

output "resource_group_name" {
  description = "Resource group."
  value       = azurerm_resource_group.this.name
}

output "resource_group_id" {
  description = "ID del resource group."
  value       = azurerm_resource_group.this.id
}

output "oidc_issuer_url" {
  description = "Emisor OIDC (workload identity)."
  value       = module.aks.oidc_issuer_url
}
