locals {
  path        = split("/", path_relative_to_include())
  environment = local.path[1]
  stack       = local.path[2]
  env         = read_terragrunt_config("${get_terragrunt_dir()}/../env.hcl").locals
  values_file = "${get_terragrunt_dir()}/../terraform.tfvars"
  values      = jsondecode(fileexists(local.values_file) ? read_tfvars_file(local.values_file) : "{}")
}

terraform_binary              = "terraform"
terragrunt_version_constraint = "~> 1.2"

remote_state {
  backend = "azurerm"
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite"
  }
  config = {
    resource_group_name  = get_env("TFSTATE_RESOURCE_GROUP", "")
    storage_account_name = get_env("TFSTATE_STORAGE_ACCOUNT", "")
    container_name       = "infra-${local.environment}"
    key                  = "${local.stack}.tfstate"
    use_azuread_auth     = true
    use_cli              = true
  }
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite"
  contents  = <<-EOT
    provider "azurerm" {
      features {}
      subscription_id = var.subscription_id
      resource_provider_registrations = "none"
      storage_use_azuread             = true
    }
  EOT
}

inputs = merge(local.env, lookup(local.values, local.stack, {}), {
  environment     = local.environment
  subscription_id = get_env("ARM_SUBSCRIPTION_ID", "")
  tenant_id       = get_env("ARM_TENANT_ID", "")
})
