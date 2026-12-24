output "client_ids" {
  description = "Client ID de cada identidad, por <tribu>/<squad>/<dominio> (variable AZURE_GH_IDENTITIES de la org)."
  value       = { for k, i in module.identity : k => i.client_id }
}

output "principal_ids" {
  description = "Object ID de cada identidad, por <tribu>/<squad>/<dominio>."
  value       = { for k, i in module.identity : k => i.principal_id }
}

output "key_vault_names" {
  description = "Key Vault de cada tribu."
  value       = { for t, kv in module.key_vault : t => kv.name }
}

output "key_vault_ids" {
  description = "ID del Key Vault de cada tribu."
  value       = { for t, kv in module.key_vault : t => kv.id }
}
