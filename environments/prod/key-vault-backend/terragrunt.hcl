include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/key-vault/unit.hcl"
}

inputs = {
  key_vault_name = "kv-ncd-backend-prd"

  role_assignments = {
    devsecops = { role = "Key Vault Secrets Officer", principal_id = "00000000-0000-0000-0000-000000000000", principal_type = "Group" }
  }
}
