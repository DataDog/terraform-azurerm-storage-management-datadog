# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

# Multi-subscription example - discover opted-in storage accounts across every subscription
# under a management group with Azure Resource Graph, then enable them with one module call.

terraform {
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.0"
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

provider "azapi" {
  # Uses the same Azure credentials as the azurerm provider
}

provider "azurerm" {
  features {}
  # One provider is enough: every resource is addressed by its full ID, which includes its subscription.
  # This subscription is only the provider's default.
  subscription_id = "00000000-0000-0000-0000-000000000000"
}

provider "azuread" {
  # Uses the same Azure credentials as the azurerm provider
}

provider "datadog" {
  # Reads credentials from your environment (shell, .env file or CI secrets):
  #   export DD_API_KEY="your-api-key"
  #   export DD_APP_KEY="your-app-key"
  #   export DD_HOST="https://api.datadoghq.com"  # your Datadog site, e.g. https://api.datadoghq.eu
}

locals {
  # Scope of this Terraform state. Use one state per management group (or per business unit)
  # to keep each plan small; see "Many Subscriptions" in the module README.
  management_group_id = "my-management-group"

  # Only storage accounts tagged datadog-storage-management=enabled are configured, so accounts
  # with their own blob inventory or lifecycle policies are never touched by accident.
  opt_in_tag_name  = "datadog-storage-management"
  opt_in_tag_value = "enabled"

  # Optional sharding for management groups with more than 1000 opted-in storage accounts.
  # Leave empty to manage every subscription in one state. Otherwise run one state per prefix:
  # "0", "1", ... "f" gives 16 shards; two characters ("00" ... "ff") gives 256.
  # Subscription IDs never change, so a storage account always stays in the same state.
  subscription_id_prefix = ""
}

# Azure Resource Graph returns at most 1000 rows per request.
data "azapi_resource_action" "storage_accounts" {
  type        = "Microsoft.ResourceGraph@2022-10-01"
  resource_id = "/providers/Microsoft.ResourceGraph"
  action      = "resources"
  method      = "POST"

  body = {
    managementGroups = [local.management_group_id]
    query            = <<-EOQ
      resources
      | where type =~ 'microsoft.storage/storageaccounts'
      | where tags['${local.opt_in_tag_name}'] =~ '${local.opt_in_tag_value}'
      %{~if local.subscription_id_prefix != ""~}
      | where subscriptionId startswith '${local.subscription_id_prefix}'
      %{~endif~}
      | project id
      | order by id asc
    EOQ
    options = {
      resultFormat = "objectArray"
      "$top"       = 1000
    }
  }

  response_export_values = ["data", "count", "totalRecords"]

  lifecycle {
    precondition {
      condition     = can(regex("^[0-9a-f]{0,2}$", local.subscription_id_prefix))
      error_message = "subscription_id_prefix must be empty or one or two lowercase hex characters (0-9, a-f)."
    }
    postcondition {
      condition     = self.output.count == self.output.totalRecords
      error_message = "Resource Graph matched more than 1000 storage accounts. Split them across more Terraform states with subscription_id_prefix or child management groups."
    }
  }
}

module "datadog_storage_management" {
  source = "../../"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids                = [for account in data.azapi_resource_action.storage_accounts.output.data : account.id]
}
