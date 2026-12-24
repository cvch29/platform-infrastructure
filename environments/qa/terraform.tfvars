aks = {
  admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
  sku_tier               = "Free"
  zones                  = ["1"]

  system_pool = { vm_size = "Standard_D2s_v5", min = 1, max = 3 }

  node_pools = {
    apps = { vm_size = "Standard_D4s_v5", min = 1, max = 4 }
  }
}

apim = {
  publisher_name        = "Mi Organización"
  publisher_email       = "devsecops@mi-dominio.com"
  apim_sku_name         = "Developer_1"
  create_resource_group = false
}

foundation = {
  address_space = ["10.20.0.0/16"]

  subnets = {
    snet-aks               = { address_prefix = "10.20.0.0/20" }
    snet-private-endpoints = { address_prefix = "10.20.16.0/24" }
    snet-postgres          = { address_prefix = "10.20.17.0/28", delegation = "Microsoft.DBforPostgreSQL/flexibleServers" }
    snet-apim = {
      address_prefix = "10.20.18.0/26"
      rules = {
        https      = { priority = 100, source = "Internet", ports = ["443"] }
        management = { priority = 110, source = "ApiManagement", ports = ["3443"] }
        probe      = { priority = 120, source = "AzureLoadBalancer", ports = ["6390"] }
      }
    }
  }

  log_retention_days = 30
  log_daily_quota_gb = 2
}

functions = {
  function_plan_sku = "EP1"
}

identities = {
  identities = {
    deploy = ["aks-user", "functions", "apim"]
  }
}

key-vault-backend = {
  key_vault_name = "kv-ncd-backend-qa"
}

key-vault-mobile = {
  key_vault_name = "kv-ncd-mobile-qa"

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
