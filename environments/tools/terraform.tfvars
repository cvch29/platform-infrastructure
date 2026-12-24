aks = {
  admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
  sku_tier               = "Free"
  zones                  = ["1"]

  system_pool = { vm_size = "Standard_D2s_v5", min = 1, max = 3 }

  node_pools = {
    apps      = { vm_size = "Standard_D4s_v5", min = 1, max = 4 }
    runners   = { vm_size = "Standard_D4s_v5", min = 0, max = 4, labels = { workload = "arc-runners" }, taints = ["workload=arc-runners:NoSchedule"] }
    runnersdk = { vm_size = "Standard_D4s_v5", min = 0, max = 4, labels = { workload = "arc-docker" }, taints = ["workload=arc-docker:NoSchedule"] }
  }
}

foundation = {
  address_space = ["10.40.0.0/16"]

  subnets = {
    snet-aks               = { address_prefix = "10.40.0.0/20" }
    snet-private-endpoints = { address_prefix = "10.40.16.0/24" }
  }

  log_retention_days = 30
  log_daily_quota_gb = 2
}
