output "client_ids" {
  description = "Client ID de cada identidad (secrets AZURE_CLIENT_ID_*)."
  value       = { for k, i in module.identity : k => i.client_id }
}

output "ids" {
  description = "ID de cada identidad (variable SELFSERVICE_AZURE_IDENTITIES)."
  value       = { for k, i in module.identity : k => i.id }
}
