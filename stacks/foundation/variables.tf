variable "address_space" {
  description = "CIDR de la VNet (sin solaparse entre ambientes)."
  type        = list(string)
}

variable "subnets" {
  description = "Subnets y reglas de NSG (ver módulo network)."
  type = map(object({
    address_prefix          = string
    delegation              = optional(string)
    default_outbound_access = optional(bool, false)
    rules = optional(map(object({
      priority    = number
      direction   = optional(string, "Inbound")
      access      = optional(string, "Allow")
      protocol    = optional(string, "Tcp")
      source      = string
      destination = optional(string, "VirtualNetwork")
      ports       = list(string)
    })), {})
  }))
}

variable "peerings" {
  description = "VNets remotas por nombre (ID)."
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "Retención de Log Analytics."
  type        = number
  default     = 30
}

variable "log_daily_quota_gb" {
  description = "Tope diario de ingesta (-1 = sin tope)."
  type        = number
  default     = -1
}

variable "budget" {
  description = "Presupuesto mensual de rg-platform-<env>. null = sin presupuesto."
  type = object({
    amount         = number
    start_date     = string
    contact_emails = list(string)
  })
  default = null
}
