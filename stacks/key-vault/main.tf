module "key_vault" {
  source = "git::https://github.com/cvch29/platform-terraform-modules.git//modules/key-vault?ref=v1.0.0"

  name                       = coalesce(var.key_vault_name, "kv-${var.organization}-${var.environment}")
  resource_group_name        = var.resource_group_name
  location                   = var.location
  tenant_id                  = var.tenant_id
  allowed_ip_ranges          = var.allowed_ip_ranges
  role_assignments           = var.role_assignments
  log_analytics_workspace_id = var.log_analytics_workspace_id
  tags                       = local.tags

  private_endpoint = {
    subnet_id   = var.subnet_ids["snet-private-endpoints"]
    dns_zone_id = var.dns_zone_ids["vault"]
  }
}
