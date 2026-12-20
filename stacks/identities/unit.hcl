locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/identities"
}

dependency "aks" {
  config_path                             = "../aks"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.aks
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

dependency "functions" {
  config_path                             = "../functions"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.functions
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

dependency "apim" {
  config_path                             = "../apim"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.apim
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  scopes = {
    aks       = dependency.aks.outputs.id
    functions = dependency.functions.outputs.resource_group_id
    apim      = dependency.apim.outputs.id
  }
}
