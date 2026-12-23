include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/registry/unit.hcl"
}

inputs = {
  registry_name = "acrcvch29"
  registry_sku  = "Standard"
}
