output "postgresql_fqdn" {
  description = "Host de PostgreSQL."
  value       = one(module.postgresql[*].fqdn)
}

output "service_bus_name" {
  description = "Namespace de Service Bus."
  value       = one(module.service_bus[*].name)
}
