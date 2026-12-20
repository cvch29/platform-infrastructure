package main

import rego.v1

allowed_locations := {"eastus2", "centralus", "global"}

protected := {
	"azurerm_kubernetes_cluster",
	"azurerm_key_vault",
	"azurerm_container_registry",
	"azurerm_postgresql_flexible_server",
	"azurerm_postgresql_flexible_server_database",
	"azurerm_storage_account",
	"azurerm_virtual_network",
	"azurerm_api_management",
	"azurerm_servicebus_namespace",
	"azurerm_resource_group",
}

changes contains r if {
	some r in input.resource_changes
	r.mode == "managed"
	r.change.actions != ["no-op"]
}

created contains r if {
	some r in changes
	some a in r.change.actions
	a in {"create", "update"}
}

deny contains msg if {
	some r in changes
	r.type in protected
	"delete" in r.change.actions
	msg := sprintf("%s: el plan elimina o reemplaza un recurso protegido (%s)", [r.address, r.type])
}

deny contains msg if {
	some r in created
	loc := r.change.after.location
	not normalize(loc) in allowed_locations
	msg := sprintf("%s: región %s no permitida", [r.address, loc])
}

deny contains msg if {
	some r in created
	some tag in {"environment", "managed-by", "owner"}
	tags := object.get(r.change.after, "tags", "sin-tags")
	tags != "sin-tags"
	is_unset(tags, tag)
	not object.get(r.change, ["after_unknown", "tags"], false) == true
	msg := sprintf("%s: falta la etiqueta %s", [r.address, tag])
}

deny contains msg if {
	some r in created
	r.type == "azurerm_role_assignment"
	role := r.change.after.role_definition_name
	role in {"Owner", "User Access Administrator", "Role Based Access Control Administrator"}
	msg := sprintf("%s: no se otorga %s desde el pipeline", [r.address, role])
}

deny contains msg if {
	some r in created
	r.type == "azurerm_network_security_rule"
	after := r.change.after
	after.direction == "Inbound"
	after.access == "Allow"
	after.source_address_prefix in {"*", "Internet", "0.0.0.0/0"}
	some port in {"22", "3389", "*"}
	port in after.destination_port_ranges
	msg := sprintf("%s: puerto %s abierto a Internet", [r.address, port])
}

deny contains msg if {
	some r in created
	r.type == "azurerm_public_ip"
	msg := sprintf("%s: sin IP públicas propias; exponer por APIM", [r.address])
}

warn contains msg if {
	some r in created
	r.type == "azurerm_kubernetes_cluster"
	r.change.after.private_cluster_enabled == false
	count(object.get(r.change.after, "api_server_access_profile", [])) == 0
	msg := sprintf("%s: API server público sin restricción de IP (protegido solo por Entra ID)", [r.address])
}

normalize(loc) := lower(replace(loc, " ", ""))

is_unset(tags, _) if tags == null

is_unset(tags, tag) if object.get(tags, tag, "") == ""
