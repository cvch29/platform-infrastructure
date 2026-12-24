include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/aks/unit.hcl"
}

inputs = {
  admin_group_object_ids = ["74f6e75b-45f4-47ff-ba18-733fd6f2c532"]
  sku_tier               = "Free"
  zones                  = []

  system_pool = { vm_size = "Standard_D2als_v6", min = 1, max = 1, os_disk_size_gb = 30 }

  node_pools = {
    apps = { vm_size = "Standard_D2als_v6", min = 1, max = 1, os_disk_size_gb = 30 }
  }
}
