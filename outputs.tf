# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

output "inventory_container_ids" {
  description = "Map of storage account name to the resource ID of its inventory container."
  value       = { for name, container in azurerm_storage_container.inventory : name => container.id }
}
