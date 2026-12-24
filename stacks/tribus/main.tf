locals {
  env_short          = { dev = "dev", qa = "qa", prod = "prd" }
  github_environment = coalesce(var.github_environment, var.environment)

  entries = { for e in var.registro : "${e.tribu}/${e.squad}/${e.dominio}" => e }
  tribus  = toset([for e in var.registro : e.tribu])

  grants = {
    registry-push = { role = "AcrPush", scope = lookup(var.scopes, "registry", null) }
    aks-user      = { role = "Azure Kubernetes Service Cluster User Role", scope = lookup(var.scopes, "aks", null) }
    aks-deploy    = { role = "Azure Kubernetes Service RBAC Admin", scope = lookup(var.scopes, "aks", null) }
    functions     = { role = "Website Contributor", scope = lookup(var.scopes, "functions", null) }
    apim          = { role = "API Management Service Contributor", scope = lookup(var.scopes, "apim", null) }
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-tribus-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "key_vault" {
  source   = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/key-vault?ref=main"
  for_each = local.tribus

  name                       = "${var.key_vault_prefix}-${each.key}-${lookup(local.env_short, var.environment, var.environment)}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = var.location
  tenant_id                  = var.tenant_id
  allowed_ip_ranges          = var.key_vault_allowed_ip_ranges
  public_network_access      = var.key_vault_public_network_access
  log_analytics_workspace_id = var.log_analytics_workspace_id
  tags                       = merge(local.tags, { tribu = each.key })

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = var.devsecops_group_object_id, principal_type = "Group" }
    tribu     = { role = "Key Vault Secrets Officer", principal_id = var.catalog_tribus[each.key].secrets_officer_group, principal_type = "Group" }
  }

  private_endpoint = {
    subnet_id   = var.subnet_ids["snet-private-endpoints"]
    dns_zone_id = var.dns_zone_ids["vault"]
  }
}

module "identity" {
  source   = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/managed-identity?ref=main"
  for_each = local.entries

  name                = "id-gh-${each.value.tribu}-${each.value.squad}-${each.value.dominio}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  tags                = merge(local.tags, { tribu = each.value.tribu, squad = each.value.squad, dominio = each.value.dominio })

  federated_credentials = {
    "github-${local.github_environment}" = {
      issuer  = var.github.issuer
      subject = "repository_owner_id:${var.github.owner_id}:repo_property_tribu:${each.value.tribu}:repo_property_squad:${each.value.squad}:repo_property_dominio:${each.value.dominio}:environment:${local.github_environment}"
    }
  }

  role_assignments = {
    for g in var.catalog_dominios[each.value.dominio].grants : g => (
      g == "key-vault-secrets"
      ? { role = "Key Vault Secrets User", scope = module.key_vault[each.value.tribu].id }
      : local.grants[g]
    )
  }
}
