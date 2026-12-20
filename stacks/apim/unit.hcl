locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/apim"
}

dependency "foundation" {
  config_path                             = "../foundation"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.foundation
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  subnet_ids                             = dependency.foundation.outputs.subnet_ids
  log_analytics_workspace_id             = dependency.foundation.outputs.log_analytics_workspace_id
  application_insights_connection_string = dependency.foundation.outputs.application_insights_connection_string
}
