include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/key-vault/unit.hcl"
}

locals {
  mocks = read_terragrunt_config("${dirname(find_in_parent_folders("root.hcl"))}/stacks/mocks.hcl").locals
}

dependency "shared_identities" {
  config_path                             = "../../shared/identities"
  skip_outputs                            = local.mocks.skip
  mock_outputs                            = local.mocks.identities
  mock_outputs_allowed_terraform_commands = local.mocks.commands
  mock_outputs_merge_strategy_with_state  = local.mocks.merge
}

inputs = {
  key_vault_name = "kv-ncd-backend-dev"

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = "00000000-0000-0000-0000-000000000000", principal_type = "Group" }
    ci        = { role = "Key Vault Secrets User", principal_id = dependency.shared_identities.outputs.principal_ids["ci"] }
  }
}
