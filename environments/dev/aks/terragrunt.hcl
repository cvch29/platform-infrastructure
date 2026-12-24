include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/aks/unit.hcl"
}

inputs = {
  admin_group_object_ids = ["00000000-0000-0000-0000-000000000000"]
  sku_tier               = "Free"
  zones                  = []

  system_pool = { vm_size = "Standard_B2s", min = 1, max = 1, os_disk_size_gb = 30 }

  node_pools = {
    apps = { vm_size = "Standard_B2s", min = 1, max = 1, os_disk_size_gb = 30 }
  }
}
