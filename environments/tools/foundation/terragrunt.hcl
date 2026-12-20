include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/foundation/unit.hcl"
}

inputs = {
  address_space = ["10.40.0.0/16"]

  subnets = {
    snet-aks               = { address_prefix = "10.40.0.0/20" }
    snet-private-endpoints = { address_prefix = "10.40.16.0/24" }
  }

  log_retention_days = 30
  log_daily_quota_gb = 2
}
