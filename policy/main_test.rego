package main

import rego.v1

change(type, actions, after) := {"resource_changes": [{"address": "x", "mode": "managed", "type": type, "change": {"actions": actions, "after": after}}]}

tags := {"environment": "dev", "managed-by": "platform-infrastructure", "owner": "devsecops"}

test_ok if count(deny) == 0 with input as change("azurerm_key_vault", ["create"], {"location": "East US 2", "tags": tags})

test_delete_protected if count(deny) == 1 with input as change("azurerm_key_vault", ["delete"], null)

test_replace_protected if count(deny) == 1 with input as change("azurerm_key_vault", ["delete", "create"], {"location": "eastus2", "tags": tags})

test_delete_other if count(deny) == 0 with input as change("azurerm_private_endpoint", ["delete"], null)

test_location if count(deny) == 1 with input as change("azurerm_key_vault", ["create"], {"location": "westeurope", "tags": tags})

test_tags if count(deny) == 1 with input as change("azurerm_key_vault", ["create"], {"location": "eastus2", "tags": {"environment": "dev", "managed-by": "x"}})

test_tags_null if count(deny) == 3 with input as change("azurerm_key_vault", ["create"], {"location": "eastus2", "tags": null})

test_sin_tags if count(deny) == 0 with input as change("azurerm_subnet", ["create"], {"name": "x"})

test_owner if count(deny) == 1 with input as change("azurerm_role_assignment", ["create"], {"role_definition_name": "Owner"})

test_ssh if count(deny) == 1 with input as change("azurerm_network_security_rule", ["create"], {"direction": "Inbound", "access": "Allow", "source_address_prefix": "Internet", "destination_port_ranges": ["22"]})

test_https if count(deny) == 0 with input as change("azurerm_network_security_rule", ["create"], {"direction": "Inbound", "access": "Allow", "source_address_prefix": "Internet", "destination_port_ranges": ["443"]})

test_aks_publico if count(warn) == 1 with input as change("azurerm_kubernetes_cluster", ["create"], {"location": "eastus2", "tags": tags, "private_cluster_enabled": false, "api_server_access_profile": []})
