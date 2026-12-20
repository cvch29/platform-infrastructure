include "root" {
  path = find_in_parent_folders("root.hcl")
}

locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/identities"
}

dependency "registry" {
  config_path                             = "../registry"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.registry
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  scopes = { registry = dependency.registry.outputs.id }

  identities = {
    ci = ["registry-push"]
  }
}
