locals {
  mode     = get_env("INFRA_MOCKS", "")
  skip     = local.mode == "always"
  commands = local.mode == "" ? ["none"] : ["init", "validate", "plan"]
  merge    = local.mode == "" ? "no_merge" : "shallow"

  zero = "00000000-0000-0000-0000-000000000000"
  rg   = "/subscriptions/${local.zero}/resourceGroups/rg-mock"
  net  = "${local.rg}/providers/Microsoft.Network"

  foundation = {
    resource_group_name                    = "rg-mock"
    subnet_ids                             = { for s in ["snet-aks", "snet-apim", "snet-private-endpoints", "snet-postgres"] : s => "${local.net}/virtualNetworks/mock/subnets/${s}" }
    dns_zone_ids                           = { for z in ["vault", "blob", "servicebus", "postgres"] : z => "${local.net}/privateDnsZones/${z}.mock" }
    log_analytics_workspace_id             = "${local.rg}/providers/Microsoft.OperationalInsights/workspaces/mock"
    application_insights_connection_string = "InstrumentationKey=${local.zero}"
  }
  registry   = { id = "${local.rg}/providers/Microsoft.ContainerRegistry/registries/mock" }
  aks        = { id = "${local.rg}/providers/Microsoft.ContainerService/managedClusters/mock", oidc_issuer_url = "https://oidc.mock/${local.zero}/" }
  key_vault  = { id = "${local.rg}/providers/Microsoft.KeyVault/vaults/mock" }
  identities = { principal_ids = { ci = local.zero } }
  functions  = { resource_group_id = local.rg }
  apim       = { id = "${local.rg}/providers/Microsoft.ApiManagement/service/mock" }
}
