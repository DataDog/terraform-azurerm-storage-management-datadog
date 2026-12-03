# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

# Example with blob access logging enabled for prefix-level metrics

terraform {
  required_providers {
    azapi = {
      source = "Azure/azapi"
    }
    azurerm = {
      source = "hashicorp/azurerm"
    }
    azuread = {
      source = "hashicorp/azuread"
    }
    datadog = {
      source = "DataDog/datadog"
    }
  }
}

provider "azurerm" {
  features {}
  # Configure via: az login
  # Or environment variables: ARM_SUBSCRIPTION_ID, ARM_TENANT_ID, ARM_CLIENT_ID, ARM_CLIENT_SECRET
  subscription_id = "00000000-0000-0000-0000-000000000000"
}

provider "azuread" {
  # Uses the same Azure credentials as the azurerm provider
}

provider "azapi" {
  # Uses the same Azure credentials as the azurerm provider
}

provider "datadog" {
  # Reads credentials from your environment (shell, .env file or CI secrets):
  #   export DD_API_KEY="your-api-key"
  #   export DD_APP_KEY="your-app-key"
  #   export DD_HOST="https://api.datadoghq.com"  # your Datadog site, e.g. https://api.datadoghq.eu
}

# Existing Event Hub that the Datadog log forwarder reads (one per region).
# It must be in the same region as the storage accounts.
# See: https://docs.datadoghq.com/logs/guide/azure-manual-log-forwarding/
data "azurerm_eventhub_namespace_authorization_rule" "datadog" {
  name                = "RootManageSharedAccessKey"
  namespace_name      = "datadog-eventhub-namespace"
  resource_group_name = "datadog-log-forwarding-rg"
}

# Configure Storage Management with access logging
module "datadog_storage_management" {
  source = "../../"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/myappdata",
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/mylogs",
  ]

  # Auto-delete inventory reports after 3 days to prevent storage growth
  # WARNING: This overwrites ALL existing lifecycle management rules on each storage account
  manage_inventory_retention = true

  # Send blob access logs to the Datadog log forwarder for prefix-level metrics
  enable_access_logging                     = true
  access_log_eventhub_authorization_rule_id = data.azurerm_eventhub_namespace_authorization_rule.datadog.id
  access_log_eventhub_name                  = "datadog-eventhub"
}
