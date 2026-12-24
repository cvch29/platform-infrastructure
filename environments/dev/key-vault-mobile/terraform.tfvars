key_vault_name = "kv-ncd-mobile-dev"

role_assignments = {
  devsecops = { role = "Key Vault Secrets Officer", principal_id = "74f6e75b-45f4-47ff-ba18-733fd6f2c532", principal_type = "Group" }
}
