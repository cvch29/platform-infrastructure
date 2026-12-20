include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/aks/unit.hcl"
}

inputs = {
  admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
  sku_tier               = "Standard"
  zones                  = ["1", "2", "3"]

  system_pool = { vm_size = "Standard_D2s_v5", min = 3, max = 5 }

  node_pools = {
    apps = { vm_size = "Standard_D4s_v5", min = 3, max = 10 }
  }
}
