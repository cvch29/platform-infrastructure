locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/workload-identities"
}

dependency "aks" {
  config_path                             = "../aks"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.aks
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

dependency "key_vault" {
  config_path                             = "../key-vault-backend"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.key_vault
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  oidc_issuer_url = dependency.aks.outputs.oidc_issuer_url
  key_vault_id    = dependency.key_vault.outputs.id
}
