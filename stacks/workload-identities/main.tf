resource "azurerm_resource_group" "this" {
  name     = "rg-workload-identities-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "workload" {
  source   = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/managed-identity?ref=v1.0.0"
  for_each = var.workloads

  name                = "id-wl-${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  tags                = merge(local.tags, { workload = each.key, namespace = each.value.namespace })

  federated_credentials = {
    "aks-${var.environment}" = {
      issuer  = var.oidc_issuer_url
      subject = "system:serviceaccount:${each.value.namespace}:${coalesce(each.value.service_account, each.key)}"
    }
  }

  role_assignments = length(each.value.key_vault_secrets) == 0 ? {
    key-vault = { role = "Key Vault Secrets User", scope = var.key_vault_id }
    } : {
    for s in each.value.key_vault_secrets : "secret-${s}" => { role = "Key Vault Secrets User", scope = "${var.key_vault_id}/secrets/${s}" }
  }
}
