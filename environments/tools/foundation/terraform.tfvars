address_space = ["10.40.0.0/16"]

subnets = {
  snet-aks               = { address_prefix = "10.40.0.0/20" }
  snet-private-endpoints = { address_prefix = "10.40.16.0/24" }
}

log_retention_days = 30
log_daily_quota_gb = 2
