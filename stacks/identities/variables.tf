variable "scopes" {
  description = "ID del recurso de cada permiso usado: registry (registry-push), aks (aks-user), functions y apim."
  type        = map(string)
}

variable "identities" {
  description = "Identidades y sus permisos: registry-push | aks-user | aks-deploy | aks-admin | functions | apim."
  type        = map(list(string))
  validation {
    condition     = alltrue([for g in flatten(values(var.identities)) : contains(["registry-push", "aks-user", "aks-deploy", "aks-admin", "functions", "apim"], g)])
    error_message = "identities: registry-push | aks-user | aks-deploy | aks-admin | functions | apim."
  }
}
