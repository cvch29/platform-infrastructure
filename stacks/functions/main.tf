resource "azurerm_resource_group" "this" {
  name     = "rg-func-${var.environment}"
  location = var.location
  tags     = local.tags
}

# module "plan" {
#   source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/service-plan?ref=main"
#
#   name                = "asp-func-${var.environment}"
#   resource_group_name = azurerm_resource_group.this.name
#   location            = var.location
#   sku_name            = var.function_plan_sku
#   tags                = local.tags
# }
