resource "azurerm_resource_group" "this" {
  name     = "rg-platform-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/network?ref=v1.0.0"

  name                = "vnet-platform-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  address_space       = var.address_space
  subnets             = var.subnets
  peerings            = var.peerings
  tags                = local.tags
}

module "private_dns" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/private-dns?ref=v1.0.0"

  resource_group_name = azurerm_resource_group.this.name
  virtual_network_id  = module.network.id
  tags                = local.tags
  zones = {
    vault      = "privatelink.vaultcore.azure.net"
    blob       = "privatelink.blob.core.windows.net"
    servicebus = "privatelink.servicebus.windows.net"
    postgres   = "platform-${var.environment}.private.postgres.database.azure.com"
  }
}

module "monitoring" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/monitoring?ref=v1.0.0"

  name                      = "log-platform-${var.environment}"
  application_insights_name = "appi-platform-${var.environment}"
  resource_group_name       = azurerm_resource_group.this.name
  location                  = var.location
  retention_in_days         = var.log_retention_days
  daily_quota_gb            = var.log_daily_quota_gb
  tags                      = local.tags
}

module "budget" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/budget?ref=v1.0.0"
  count  = var.budget == null ? 0 : 1

  name              = "budget-platform-${var.environment}"
  resource_group_id = azurerm_resource_group.this.id
  amount            = var.budget.amount
  start_date        = var.budget.start_date
  contact_emails    = var.budget.contact_emails
}
