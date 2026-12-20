include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/foundation/unit.hcl"
}

inputs = {
  address_space = ["10.30.0.0/16"]

  subnets = {
    snet-aks               = { address_prefix = "10.30.0.0/20" }
    snet-private-endpoints = { address_prefix = "10.30.16.0/24" }
    snet-postgres          = { address_prefix = "10.30.17.0/28", delegation = "Microsoft.DBforPostgreSQL/flexibleServers" }
    snet-apim = {
      address_prefix = "10.30.18.0/26"
      delegation     = "Microsoft.Web/serverFarms"
    }
  }

  log_retention_days = 90
  log_daily_quota_gb = -1
}
