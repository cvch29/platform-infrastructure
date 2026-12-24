include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/identities/unit.hcl"
}

inputs = {
  identities = {
    deploy = ["aks-user", "aks-deploy", "functions", "apim"]
    tools  = ["aks-user", "aks-admin"]
  }
}
