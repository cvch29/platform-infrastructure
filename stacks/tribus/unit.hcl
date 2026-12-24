locals {
  mocks   = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
  catalog = "${dirname(find_in_parent_folders("root.hcl"))}/catalog"
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/tribus"
}

dependency "foundation" {
  config_path                             = "../foundation"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.foundation
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

dependency "registry" {
  config_path                             = "../../shared/registry"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.registry
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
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
  subnet_ids                 = dependency.foundation.outputs.subnet_ids
  dns_zone_ids               = dependency.foundation.outputs.dns_zone_ids
  log_analytics_workspace_id = dependency.foundation.outputs.log_analytics_workspace_id

  scopes = {
    registry  = dependency.registry.outputs.id
    aks       = dependency.aks.outputs.id
    functions = dependency.functions.outputs.resource_group_id
    apim      = dependency.apim.outputs.id
  }

  github           = jsondecode(file("${local.catalog}/github.json"))
  catalog_tribus   = jsondecode(file("${local.catalog}/tribus.json"))
  catalog_dominios = jsondecode(file("${local.catalog}/dominios.json"))
  registro         = jsondecode(file("${get_terragrunt_dir()}/registro.json"))
}
