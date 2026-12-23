resource "azurerm_resource_group" "this" {
  name     = "rg-registry-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "registry" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/container-registry?ref=main"

  name                = var.registry_name
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  sku                 = var.registry_sku
  replica_locations   = var.registry_replica_locations
  tags                = local.tags
}
