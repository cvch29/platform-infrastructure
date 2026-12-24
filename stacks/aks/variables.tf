variable "subnet_ids" {
  description = "Subnets del ambiente (stack foundation)."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics del ambiente (stack foundation)."
  type        = string
}

variable "container_registry_id" {
  description = "ACR del que descarga imágenes (stack registry)."
  type        = string
}

variable "admin_group_object_ids" {
  description = "Grupos de Entra ID administradores del clúster."
  type        = list(string)
}

variable "kubernetes_version" {
  description = "Versión al crear. null = la predeterminada."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "Free | Standard | Premium."
  type        = string
  default     = "Standard"
}

variable "zones" {
  description = "Zonas."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "system_pool" {
  description = "Node pool de sistema."
  type = object({
    vm_size         = string
    min             = number
    max             = number
    os_disk_size_gb = optional(number)
  })
}

variable "node_pools" {
  description = "Node pools de usuario (ver módulo aks)."
  type = map(object({
    vm_size         = string
    min             = number
    max             = number
    spot            = optional(bool, false)
    labels          = optional(map(string), {})
    taints          = optional(list(string), [])
    os_disk_size_gb = optional(number)
  }))
}

variable "private_cluster_enabled" {
  description = "API server privado (requiere runners propios en la VNet)."
  type        = bool
  default     = false
}

variable "api_authorized_ip_ranges" {
  description = "CIDR con acceso al API server."
  type        = list(string)
  default     = []
}

variable "app_routing_enabled" {
  description = "NGINX administrado."
  type        = bool
  default     = false
}
