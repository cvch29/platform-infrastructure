resource "azurerm_resource_group" "this" {
  name     = "rg-aks-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "aks" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/aks?ref=v1.0.0"

  name                       = "aks-platform-${var.environment}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = var.location
  tenant_id                  = var.tenant_id
  subnet_id                  = var.subnet_ids["snet-aks"]
  container_registry_id      = var.container_registry_id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  admin_group_object_ids     = var.admin_group_object_ids
  kubernetes_version         = var.kubernetes_version
  sku_tier                   = var.sku_tier
  zones                      = var.zones
  system_pool                = var.system_pool
  node_pools                 = var.node_pools
  private_cluster_enabled    = var.private_cluster_enabled
  api_authorized_ip_ranges   = var.api_authorized_ip_ranges
  app_routing_enabled        = var.app_routing_enabled
  tags                       = local.tags
}
