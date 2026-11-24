# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

locals {
  # Storage account names are globally unique, so they are safe for_each keys.
  # ID layout: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>
  storage_accounts = {
    for id in var.storage_account_ids : split("/", id)[8] => {
      id                  = id
      subscription_id     = split("/", id)[2]
      resource_group_name = split("/", id)[4]
    }
  }
}

################################################################################
# Inventory Destination Container
################################################################################

resource "azurerm_storage_container" "inventory" {
  for_each = local.storage_accounts

  name                  = var.inventory_container_name
  storage_account_id    = each.value.id
  container_access_type = "private"
}

################################################################################
# Blob Inventory Policy
################################################################################

# Azure allows one blob inventory policy per storage account; this replaces any existing one.
resource "azurerm_storage_blob_inventory_policy" "datadog" {
  for_each = local.storage_accounts

  storage_account_id = each.value.id

  rules {
    name                   = var.inventory_container_name
    storage_container_name = azurerm_storage_container.inventory[each.key].name
    format                 = "Csv"
    schedule               = "Daily"
    scope                  = "Blob"

    schema_fields = [
      "Name",
      "Creation-Time",
      "AccessTier",
      "Last-Modified",
      "LastAccessTime",
      "Content-Length",
      "ServerEncrypted",
      "VersionId",
      "IsCurrentVersion",
      "BlobType",
      "AccessTierInferred",
      "Snapshot",
    ]

    filter {
      blob_types            = ["blockBlob", "appendBlob", "pageBlob"]
      include_blob_versions = true
      include_snapshots     = true
      exclude_prefixes      = ["${var.inventory_container_name}/"]
    }
  }
}

################################################################################
# Inventory Retention (Optional)
################################################################################

# Azure allows one lifecycle management policy per storage account; this replaces any existing one.
resource "azurerm_storage_management_policy" "inventory_retention" {
  for_each = var.manage_inventory_retention ? local.storage_accounts : {}

  storage_account_id = each.value.id

  rule {
    name    = "DatadogInventoryRetention"
    enabled = true

    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["${var.inventory_container_name}/"]
    }

    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = 3
      }
    }
  }
}

################################################################################
# Datadog Read Access
################################################################################

resource "azurerm_role_assignment" "datadog_inventory_reader" {
  for_each = local.storage_accounts

  scope                = azurerm_storage_container.inventory[each.key].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = data.azuread_service_principal.datadog.object_id
  principal_type       = "ServicePrincipal"
}

################################################################################
# Datadog Cloud Inventory Sync Configuration
################################################################################

resource "datadog_cloud_inventory_sync_config" "inventory_sync" {
  for_each = local.storage_accounts

  cloud_provider = "azure"

  azure {
    client_id       = var.datadog_app_registration_client_id
    tenant_id       = data.azurerm_client_config.current.tenant_id
    subscription_id = each.value.subscription_id
    resource_group  = each.value.resource_group_name
    storage_account = each.key
    container       = azurerm_storage_container.inventory[each.key].name
  }

  depends_on = [
    azurerm_storage_blob_inventory_policy.datadog,
    azurerm_role_assignment.datadog_inventory_reader,
  ]
}
