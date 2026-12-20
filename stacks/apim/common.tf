terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}

variable "subscription_id" {
  description = "Suscripción del ambiente."
  type        = string
}

variable "tenant_id" {
  description = "Tenant de Entra ID."
  type        = string
}

variable "environment" {
  description = "shared | dev | qa | prod | tools."
  type        = string
  validation {
    condition     = contains(["shared", "dev", "qa", "prod", "tools"], var.environment)
    error_message = "environment: shared | dev | qa | prod | tools."
  }
}

variable "location" {
  description = "Región de Azure."
  type        = string
}

variable "organization" {
  description = "Prefijo corto de la organización para nombres globales."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.organization))
    error_message = "organization: 2-10 caracteres alfanuméricos en minúscula."
  }
}

variable "tags" {
  description = "Etiquetas adicionales."
  type        = map(string)
  default     = {}
}

locals {
  tags = merge(var.tags, {
    environment = var.environment
    managed-by  = "platform-infrastructure"
  })
}
