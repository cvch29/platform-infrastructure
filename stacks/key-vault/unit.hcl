locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/key-vault"
}

dependency "foundation" {
  config_path                             = "../foundation"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.foundation
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  resource_group_name        = dependency.foundation.outputs.resource_group_name
  subnet_ids                 = dependency.foundation.outputs.subnet_ids
  log_analytics_workspace_id = dependency.foundation.outputs.log_analytics_workspace_id
  dns_zone_ids               = dependency.foundation.outputs.dns_zone_ids
}
