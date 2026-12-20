resource "azurerm_resource_group" "this" {
  name     = "rg-data-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "postgresql" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/postgresql?ref=v1.0.0"
  count  = var.postgresql == null ? 0 : 1

  name                       = "psql-${var.organization}-${var.environment}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = var.location
  tenant_id                  = var.tenant_id
  subnet_id                  = var.subnet_ids["snet-postgres"]
  private_dns_zone_id        = var.dns_zone_ids["postgres"]
  administrator              = var.postgresql.administrator
  postgres_version           = var.postgresql.version
  sku_name                   = var.postgresql.sku_name
  storage_mb                 = var.postgresql.storage_mb
  backup_retention_days      = var.postgresql.backup_retention_days
  geo_redundant_backup       = var.postgresql.geo_redundant_backup
  high_availability          = var.postgresql.high_availability
  databases                  = var.postgresql.databases
  log_analytics_workspace_id = var.log_analytics_workspace_id
  tags                       = local.tags
}

module "service_bus" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/service-bus?ref=v1.0.0"
  count  = var.service_bus == null ? 0 : 1

  name                       = "sb-${var.organization}-${var.environment}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = var.location
  sku                        = var.service_bus.sku
  queues                     = var.service_bus.queues
  log_analytics_workspace_id = var.log_analytics_workspace_id
  tags                       = local.tags

  private_endpoint = var.service_bus.sku == "Premium" ? {
    subnet_id   = var.subnet_ids["snet-private-endpoints"]
    dns_zone_id = var.dns_zone_ids["servicebus"]
  } : null
}
