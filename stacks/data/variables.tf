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

variable "postgresql" {
  description = "PostgreSQL Flexible Server. null = no se crea."
  type = object({
    administrator = object({
      name      = string
      object_id = string
    })
    version               = optional(string, "17")
    sku_name              = optional(string, "B_Standard_B2s")
    storage_mb            = optional(number, 32768)
    backup_retention_days = optional(number, 7)
    geo_redundant_backup  = optional(bool, false)
    high_availability     = optional(bool, false)
    databases             = optional(set(string), [])
  })
  default = null
}

variable "service_bus" {
  description = "Service Bus. null = no se crea."
  type = object({
    sku    = optional(string, "Standard")
    queues = optional(set(string), [])
  })
  default = null
}
