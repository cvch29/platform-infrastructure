aks = {
  admin_group_object_ids = ["74f6e75b-45f4-47ff-ba18-733fd6f2c532"]
  sku_tier               = "Free"
  zones                  = []

  system_pool = { vm_size = "Standard_D2als_v6", min = 1, max = 1, os_disk_size_gb = 30 }

  node_pools = {
    apps = { vm_size = "Standard_D2as_v6", min = 1, max = 3, os_disk_size_gb = 30 }
  }
}

apim = {
  publisher_name        = "Mi Organización"
  publisher_email       = "devsecops@mi-dominio.com"
  apim_sku_name         = "Consumption_0"
  apim_vnet_integration = false
}

foundation = {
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

functions = {
  function_plan_sku = "B1"
}

identities = {
  identities = {
    deploy = ["aks-user", "aks-deploy", "functions", "apim"]
    tools  = ["aks-user", "aks-admin"]
  }
}

key-vault-backend = {
  key_vault_name = "kv-ncd-backend-dev"
}

key-vault-mobile = {
  key_vault_name = "kv-ncd-mobile-dev"

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = "74f6e75b-45f4-47ff-ba18-733fd6f2c532", principal_type = "Group" }
  }
}

tribus = {
  key_vault_prefix                = "kv-ncd"
  devsecops_group_object_id       = "74f6e75b-45f4-47ff-ba18-733fd6f2c532"
  key_vault_public_network_access = true
}

workload-identities = {
  workloads = {
    ms-inventory-golang = { namespace = "inventory" }
    ms-orders-nodejs    = { namespace = "orders" }
    ms-products-gitflow = { namespace = "products" }
    ms-products-tbd     = { namespace = "products" }
  }
}
