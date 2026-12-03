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

# azapi is used instead of azurerm_storage_container because azurerm creates the container in the
# provider's subscription, ignoring the subscription in storage_account_id. azapi uses the full ID,
# so one provider can manage storage accounts in any subscription.
resource "azapi_resource" "inventory_container" {
  for_each = local.storage_accounts

  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  name      = var.inventory_container_name
  parent_id = "${each.value.id}/blobServices/default"

  body = {
    properties = {
      publicAccess = "None"
    }
  }
}

################################################################################
# Blob Inventory Policy
################################################################################

# Azure allows one blob inventory policy per storage account; this replaces any existing one.
# azapi is used instead of azurerm_storage_blob_inventory_policy for the same cross-subscription
# reason as the container above.
resource "azapi_resource" "inventory_policy" {
  for_each = local.storage_accounts

  type      = "Microsoft.Storage/storageAccounts/inventoryPolicies@2023-05-01"
  name      = "default"
  parent_id = each.value.id

  body = {
    properties = {
      policy = {
        enabled = true
        type    = "Inventory"
        rules = [
          {
            enabled     = true
            name        = var.inventory_container_name
            destination = azapi_resource.inventory_container[each.key].name
            definition = {
              format     = "Csv"
              schedule   = "Daily"
              objectType = "Blob"
              schemaFields = [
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
              filters = {
                blobTypes           = ["blockBlob", "appendBlob", "pageBlob"]
                includeBlobVersions = true
                includeSnapshots    = true
                excludePrefix       = ["${var.inventory_container_name}/"]
              }
            }
          },
        ]
      }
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

  scope                = azapi_resource.inventory_container[each.key].id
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
    container       = azapi_resource.inventory_container[each.key].name
  }

  depends_on = [
    azapi_resource.inventory_policy,
    azurerm_role_assignment.datadog_inventory_reader,
  ]
}

################################################################################
# Blob Access Logging (Optional)
################################################################################

# Sends the blob service's access logs to an Event Hub that the Datadog log forwarder reads.
# Diagnostic settings are additive (Azure allows up to 5 per resource), so existing settings are
# kept. azapi is used for the same cross-subscription reason as the container above.
resource "azapi_resource" "blob_access_logs" {
  for_each = var.enable_access_logging ? local.storage_accounts : {}

  type      = "Microsoft.Insights/diagnosticSettings@2021-05-01-preview"
  name      = "datadog-storage-management"
  parent_id = "${each.value.id}/blobServices/default"

  body = {
    properties = {
      eventHubAuthorizationRuleId = var.access_log_eventhub_authorization_rule_id
      eventHubName                = var.access_log_eventhub_name
      logs = [
        for category in ["StorageRead", "StorageWrite", "StorageDelete"] : {
          category = category
          enabled  = true
        }
      ]
    }
  }

  lifecycle {
    precondition {
      condition     = var.access_log_eventhub_authorization_rule_id != "" && var.access_log_eventhub_name != ""
      error_message = "access_log_eventhub_authorization_rule_id and access_log_eventhub_name are required when enable_access_logging is true."
    }
  }
}
