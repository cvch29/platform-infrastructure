variable "subnet_ids" {
  description = "Subnets del ambiente (stack foundation)."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics del ambiente (stack foundation)."
  type        = string
}

variable "application_insights_connection_string" {
  description = "Application Insights (stack foundation)."
  type        = string
  sensitive   = true
}

variable "apim_resource_group_name" {
  description = "Resource group (= variable APIM_RESOURCE_GROUP de los pipelines)."
  type        = string
  default     = "rg-apim"
}

variable "create_resource_group" {
  description = "Crear el resource group. false si ya lo crea otro ambiente de la misma suscripción."
  type        = bool
  default     = true
}

variable "publisher_name" {
  description = "Organización que publica."
  type        = string
}

variable "publisher_email" {
  description = "Correo de contacto."
  type        = string
}

variable "apim_sku_name" {
  description = "SKU_capacidad. Consumption_0 exige apim_vnet_integration = false."
  type        = string
  default     = "Developer_1"
}

variable "apim_vnet_integration" {
  description = "Integrar en la subnet snet-apim."
  type        = bool
  default     = true
}
