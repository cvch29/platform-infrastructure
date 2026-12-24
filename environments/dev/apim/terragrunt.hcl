include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "stack" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/stacks/apim/unit.hcl"
}

inputs = {
  publisher_name        = "Mi Organización"
  publisher_email       = "devsecops@mi-dominio.com"
  apim_sku_name         = "Consumption_0"
  apim_vnet_integration = false
}
