variable "subnet_ids" {
  description = "Subnets del ambiente (stack foundation)."
  type        = map(string)
}

variable "dns_zone_ids" {
  description = "Zonas DNS privadas (stack foundation)."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics del ambiente (stack foundation)."
  type        = string
}

variable "scopes" {
  description = "ID del recurso de cada permiso: registry (registry-push), aks (aks-user, aks-deploy), functions y apim."
  type        = map(string)
}

variable "github" {
  description = "Organización de GitHub (catalog/github.json): owner_id (repository_owner_id) e issuer de los tokens OIDC."
  type = object({
    owner_id = string
    issuer   = string
  })
}

variable "github_environment" {
  description = "Environment de GitHub que va en el subject. null = el nombre del ambiente."
  type        = string
  default     = null
}

variable "catalog_tribus" {
  description = "Tribus, sus squads y el grupo de Entra ID que administra los secretos de la tribu (catalog/tribus.json)."
  type = map(object({
    squads                = list(string)
    secrets_officer_group = string
  }))
  validation {
    condition     = alltrue([for t in keys(var.catalog_tribus) : can(regex("^[a-z][a-z0-9]{1,12}$", t))])
    error_message = "catalog/tribus.json: el nombre de la tribu va en minúscula, sin guiones y con 13 caracteres como máximo (nombre del Key Vault)."
  }
  validation {
    condition     = alltrue([for s in flatten([for t in values(var.catalog_tribus) : t.squads]) : can(regex("^[a-z][a-z0-9-]{0,38}[a-z0-9]$", s))])
    error_message = "catalog/tribus.json: squad en kebab-case (2 a 40 caracteres)."
  }
  validation {
    condition     = alltrue([for t in values(var.catalog_tribus) : can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", t.secrets_officer_group))])
    error_message = "catalog/tribus.json: secrets_officer_group es el object ID de un grupo de Entra ID."
  }
}

variable "catalog_dominios" {
  description = "Dominios y sus permisos (catalog/dominios.json): key-vault-secrets | registry-push | aks-user | aks-deploy | functions | apim."
  type = map(object({
    grants = list(string)
  }))
  validation {
    condition     = alltrue([for d in keys(var.catalog_dominios) : can(regex("^[a-z][a-z0-9-]{0,38}[a-z0-9]$", d))])
    error_message = "catalog/dominios.json: dominio en kebab-case (2 a 40 caracteres)."
  }
  validation {
    condition     = alltrue([for g in flatten([for d in values(var.catalog_dominios) : d.grants]) : contains(["key-vault-secrets", "registry-push", "aks-user", "aks-deploy", "functions", "apim"], g)])
    error_message = "catalog/dominios.json: grants admite key-vault-secrets | registry-push | aks-user | aks-deploy | functions | apim."
  }
}

variable "registro" {
  description = "Combinaciones tribu + squad + dominio con identidad en este ambiente (registro.json, lo mantiene el workflow github-identity)."
  type = list(object({
    tribu   = string
    squad   = string
    dominio = string
  }))
  default  = []
  nullable = false
  validation {
    condition     = alltrue([for e in var.registro : contains(keys(var.catalog_tribus), e.tribu)])
    error_message = "registro.json: la tribu no está en catalog/tribus.json."
  }
  validation {
    condition     = alltrue([for e in var.registro : contains(try(var.catalog_tribus[e.tribu].squads, []), e.squad)])
    error_message = "registro.json: el squad no pertenece a la tribu en catalog/tribus.json."
  }
  validation {
    condition     = alltrue([for e in var.registro : contains(keys(var.catalog_dominios), e.dominio)])
    error_message = "registro.json: el dominio no está en catalog/dominios.json."
  }
  validation {
    condition     = length(var.registro) == length(distinct([for e in var.registro : "${e.tribu}/${e.squad}/${e.dominio}"]))
    error_message = "registro.json: hay combinaciones repetidas."
  }
  validation {
    condition     = alltrue([for e in var.registro : length("${var.key_vault_prefix}-${e.tribu}-prd") <= 24])
    error_message = "registro.json: <key_vault_prefix>-<tribu>-prd supera los 24 caracteres de un Key Vault."
  }
}

variable "key_vault_prefix" {
  description = "Prefijo de los Key Vault de tribu: <prefijo>-<tribu>-<dev | qa | prd>."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,8}$", var.key_vault_prefix))
    error_message = "key_vault_prefix: 2 a 9 caracteres en minúscula."
  }
}

variable "key_vault_public_network_access" {
  description = "Key Vault de tribu accesibles desde cualquier IP (solo para pruebas en dev)."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition     = !var.key_vault_public_network_access || var.environment == "dev"
    error_message = "key_vault_public_network_access solo se permite en dev."
  }
}

variable "key_vault_allowed_ip_ranges" {
  description = "IPs públicas con acceso a los Key Vault de tribu. Vacío = solo private endpoint."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "devsecops_group_object_id" {
  description = "Grupo de DevSecOps: Key Vault Secrets Officer en todos los Key Vault de tribu."
  type        = string
}
