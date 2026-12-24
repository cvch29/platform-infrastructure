include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/foundation/unit.hcl"
}

inputs = {
  address_space = ["10.10.0.0/16"]

  subnets = {
    snet-aks               = { address_prefix = "10.10.0.0/20" }
    snet-private-endpoints = { address_prefix = "10.10.16.0/24" }
    snet-postgres          = { address_prefix = "10.10.17.0/28", delegation = "Microsoft.DBforPostgreSQL/flexibleServers" }
    snet-apim = {
      address_prefix = "10.10.18.0/26"
      rules = {
        https      = { priority = 100, source = "Internet", ports = ["443"] }
        management = { priority = 110, source = "ApiManagement", ports = ["3443"] }
        probe      = { priority = 120, source = "AzureLoadBalancer", ports = ["6390"] }
      }
    }
  }

  log_retention_days = 30
  log_daily_quota_gb = 0.2
}
