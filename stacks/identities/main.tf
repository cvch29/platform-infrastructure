locals {
  grants = {
    registry-push = { role = "AcrPush", scope = lookup(var.scopes, "registry", null) }
    aks-user      = { role = "Azure Kubernetes Service Cluster User Role", scope = lookup(var.scopes, "aks", null) }
    aks-deploy    = { role = "Azure Kubernetes Service RBAC Admin", scope = lookup(var.scopes, "aks", null) }
    aks-admin     = { role = "Azure Kubernetes Service RBAC Cluster Admin", scope = lookup(var.scopes, "aks", null) }
    functions     = { role = "Website Contributor", scope = lookup(var.scopes, "functions", null) }
    apim          = { role = "API Management Service Contributor", scope = lookup(var.scopes, "apim", null) }
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-identities-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "identity" {
  source   = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/managed-identity?ref=main"
  for_each = var.identities

  name                = "id-${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  role_assignments    = { for g in each.value : g => local.grants[g] }
  tags                = local.tags
}
