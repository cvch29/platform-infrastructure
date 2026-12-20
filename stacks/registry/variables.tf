variable "registry_name" {
  description = "Nombre del ACR (= ACR_LOGIN_SERVER sin .azurecr.io)."
  type        = string
}

variable "registry_sku" {
  description = "Standard | Premium."
  type        = string
  default     = "Standard"
}

variable "registry_replica_locations" {
  description = "Réplicas (Premium)."
  type        = set(string)
  default     = []
}
