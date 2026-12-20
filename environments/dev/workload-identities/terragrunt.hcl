include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/workload-identities/unit.hcl"
}

inputs = {
  workloads = {
    ms-inventory-golang = { namespace = "inventory" }
    ms-orders-nodejs    = { namespace = "orders" }
    ms-products-gitflow = { namespace = "products" }
    ms-products-tbd     = { namespace = "products" }
  }
}
