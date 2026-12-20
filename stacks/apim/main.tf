resource "azurerm_resource_group" "this" {
  count    = var.create_resource_group ? 1 : 0
  name     = var.apim_resource_group_name
  location = var.location
  tags     = local.tags
}

module "apim" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/api-management?ref=v1.0.0"

  name                                   = "apim-${var.organization}-${var.environment}"
  resource_group_name                    = var.create_resource_group ? azurerm_resource_group.this[0].name : var.apim_resource_group_name
  location                               = var.location
  publisher_name                         = var.publisher_name
  publisher_email                        = var.publisher_email
  sku_name                               = var.apim_sku_name
  subnet_id                              = var.apim_vnet_integration ? var.subnet_ids["snet-apim"] : null
  application_insights_connection_string = var.application_insights_connection_string
  log_analytics_workspace_id             = var.log_analytics_workspace_id
  tags                                   = local.tags
}
