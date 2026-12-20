variable "oidc_issuer_url" {
  description = "Issuer OIDC del AKS del ambiente."
  type        = string
}

variable "key_vault_id" {
  description = "ID del Key Vault del ambiente."
  type        = string
}

variable "workloads" {
  description = "Servicios que leen secretos del Key Vault con Workload Identity, por nombre del servicio. service_account vacío = el nombre del servicio (service.name del chart). key_vault_secrets vacío = lectura de todo el Key Vault; con nombres, solo esos secretos."
  type = map(object({
    namespace         = string
    service_account   = optional(string, "")
    key_vault_secrets = optional(list(string), [])
  }))
  default  = {}
  nullable = false
  validation {
    condition     = alltrue([for k in keys(var.workloads) : can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", k))])
    error_message = "workloads: el nombre del servicio debe ser kebab-case (máximo 63 caracteres)."
  }
  validation {
    condition     = alltrue([for w in values(var.workloads) : can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", w.namespace))])
    error_message = "workloads: namespace inválido."
  }
  validation {
    condition     = alltrue([for w in values(var.workloads) : w.service_account == "" || can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", w.service_account))])
    error_message = "workloads: service_account inválido."
  }
  validation {
    condition     = alltrue([for s in flatten([for w in values(var.workloads) : w.key_vault_secrets]) : can(regex("^[0-9A-Za-z-]{1,127}$", s))])
    error_message = "workloads: key_vault_secrets admite solo nombres de secreto de Key Vault (letras, números y guiones)."
  }
}
