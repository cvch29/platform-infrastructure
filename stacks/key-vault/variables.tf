variable "subnet_ids" {
  description = "Subnets del ambiente (stack foundation)."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics del ambiente (stack foundation)."
  type        = string
}

variable "dns_zone_ids" {
  description = "Zonas DNS privadas (stack foundation)."
  type        = map(string)
}

variable "resource_group_name" {
  description = "Resource group base (stack foundation)."
  type        = string
}

variable "key_vault_name" {
  description = "Nombre global. null = kv-<organization>-<environment>."
  type        = string
  default     = null
}

variable "allowed_ip_ranges" {
  description = "IPs públicas con acceso. Vacío = solo private endpoint."
  type        = list(string)
  default     = []
}

variable "role_assignments" {
  description = "Roles sobre el vault (ver módulo key-vault)."
  type = map(object({
    role           = string
    principal_id   = string
    principal_type = optional(string, "ServicePrincipal")
  }))
  default = {}
}
