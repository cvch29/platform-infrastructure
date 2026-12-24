aks = {
  admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
  sku_tier               = "Standard"
  zones                  = ["1", "2", "3"]

  system_pool = { vm_size = "Standard_D2s_v5", min = 3, max = 5 }

  node_pools = {
    apps = { vm_size = "Standard_D4s_v5", min = 3, max = 10 }
  }
}

apim = {
  publisher_name  = "Mi Organización"
  publisher_email = "devsecops@mi-dominio.com"
  apim_sku_name   = "StandardV2_1"
}

foundation = {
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

functions = {
  function_plan_sku = "EP2"
}

identities = {
  identities = {
    deploy = ["aks-user", "functions", "apim"]
  }
}

key-vault-backend = {
  key_vault_name = "kv-ncd-backend-prd"

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = "00000000-0000-0000-0000-000000000000", principal_type = "Group" }
  }
}

key-vault-mobile = {
  key_vault_name = "kv-ncd-mobile-prd"

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = "00000000-0000-0000-0000-000000000000", principal_type = "Group" }
  }
}

tribus = {
  key_vault_prefix          = "kv-ncd"
  devsecops_group_object_id = "00000000-0000-0000-0000-000000000000"
}

workload-identities = {
  workloads = {
    ms-inventory-golang = { namespace = "inventory" }
    ms-orders-nodejs    = { namespace = "orders" }
    ms-products-gitflow = { namespace = "products" }
    ms-products-tbd     = { namespace = "products" }
  }
}
