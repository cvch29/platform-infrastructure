output "resource_group_name" {
  description = "Resource group base."
  value       = azurerm_resource_group.this.name
}

output "subnet_ids" {
  description = "Subnets."
  value       = module.network.subnet_ids
}

output "dns_zone_ids" {
  description = "Zonas DNS privadas."
  value       = module.private_dns.zone_ids
}

output "log_analytics_workspace_id" {
  description = "Workspace."
  value       = module.monitoring.workspace_id
}

output "application_insights_connection_string" {
  description = "Application Insights."
  value       = module.monitoring.application_insights_connection_string
  sensitive   = true
}
