admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
sku_tier               = "Free"
zones                  = ["1"]

system_pool = { vm_size = "Standard_D2s_v5", min = 1, max = 3 }

node_pools = {
  apps = { vm_size = "Standard_D4s_v5", min = 1, max = 4 }
}
