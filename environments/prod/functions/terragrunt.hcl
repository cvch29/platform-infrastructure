include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/functions/unit.hcl"
}

inputs = {
  function_plan_sku = "EP2"
}
