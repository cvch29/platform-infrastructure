include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/aks/unit.hcl"
}

inputs = {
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
