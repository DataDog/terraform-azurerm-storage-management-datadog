# Datadog Storage Management for Azure

Terraform module to configure [Datadog Storage Management](https://docs.datadoghq.com/infrastructure/storage_management/azure_blob_storage/) for Azure Blob Storage.

## Features

- Creates an inventory container in each storage account
- Configures a daily Blob Inventory policy on each storage account
- Grants the Datadog App Registration `Storage Blob Data Reader` on the inventory container
- Registers each inventory location with Datadog
- Optionally auto-deletes inventory reports after 3 days
- Optionally sends blob access logs to the Datadog log forwarder for prefix-level metrics (requires an existing Datadog log forwarder Event Hub)

## Prerequisites

1. **Datadog Azure Integration**: An existing [Datadog Azure integration](https://docs.datadoghq.com/integrations/azure/) using an **App Registration**. The Azure Marketplace integration is not supported by Storage Management.
2. **Storage Accounts**: Existing storage accounts to monitor
3. **Datadog Credentials**: API and App keys for the Datadog provider
4. **Azure Permissions**: The identity running Terraform needs to:
   - Create containers, blob inventory policies and lifecycle management policies on the storage accounts (for example `Storage Account Contributor`)
   - Create role assignments on the storage accounts (for example `User Access Administrator` or `Owner`)
   - Read service principals in Microsoft Entra ID
   - For access logging: create diagnostic settings on the storage accounts (for example `Monitoring Contributor`) and use the Event Hub namespace authorization rule (`Microsoft.EventHub/namespaces/authorizationRules/listkeys/action`)
   - For access logging: the `Microsoft.Insights` resource provider must be registered in every subscription that has a storage account: `az provider register --namespace Microsoft.Insights --subscription <subscription-id>`
5. **Datadog Log Forwarder** (optional): For access logging, set up the [Datadog log forwarder](https://docs.datadoghq.com/logs/guide/azure-manual-log-forwarding/) with an Event Hub in the same region as the storage accounts

## Quick Start

### Installation

Add the module to your Terraform configuration and download it with `terraform init`:

```hcl
module "datadog_storage_management" {
  source  = "DataDog/storage-management-datadog/azurerm"
  version = "~> 1.0"

  datadog_app_registration_client_id = "<client ID of your Datadog App Registration>"
  storage_account_ids                = ["<storage account resource ID>"]
}
```

Configure the four providers as shown in [Provider Configuration](#provider-configuration).

### Getting Started

1. Copy the [basic example](examples/basic) and replace the subscription ID, App Registration client ID and storage account IDs with your own.
2. Export your Datadog credentials (`DD_API_KEY`, `DD_APP_KEY` and `DD_HOST`) and log in to Azure with `az login`.
3. Run `terraform init`, then `terraform plan`. Check that the plan only touches the storage accounts you listed, because the module replaces their blob inventory policy (see [Limitations](#limitations)).
4. Run `terraform apply`. The `inventory_container_ids` output lists the inventory container created in each storage account.
5. Azure generates the first inventory report within 24-48 hours. Your storage accounts then appear in [Datadog Storage Management](https://docs.datadoghq.com/infrastructure/storage_management/azure_blob_storage/).

## Provider Configuration

```hcl
provider "datadog" {
  # Reads credentials from your environment (shell, .env file or CI secrets):
  #   export DD_API_KEY="your-api-key"
  #   export DD_APP_KEY="your-app-key"
  #   export DD_HOST="https://api.datadoghq.com"  # your Datadog site, e.g. https://api.datadoghq.eu
}

provider "azurerm" {
  features {}
  subscription_id = "00000000-0000-0000-0000-000000000000"

  # Azure credentials can be configured via:
  # - Azure CLI (az login)
  # - Environment variables (ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID)
  # - Managed identity
  # See: https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs#authenticating-to-azure
}

provider "azuread" {
  # Uses the same Azure credentials as the azurerm provider
}

provider "azapi" {
  # Uses the same Azure credentials as the azurerm provider
}
```

## Usage

### Basic Usage

```hcl
module "datadog_storage_management" {
  source  = "DataDog/storage-management-datadog/azurerm"
  version = "~> 1.0"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/myappdata",
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/mylogs",
  ]
}
```

### With Inventory Retention

Without retention, inventory reports accumulate daily. To delete them automatically after 3 days:

```hcl
module "datadog_storage_management" {
  source  = "DataDog/storage-management-datadog/azurerm"
  version = "~> 1.0"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/myappdata",
  ]

  # WARNING: Only enable on storage accounts with no other lifecycle management rules
  manage_inventory_retention = true
}
```

### With Access Logging (Prefix-Level Metrics)

Sends each storage account's `StorageRead`, `StorageWrite` and `StorageDelete` logs to the Event Hub read by the Datadog log forwarder. See the [access logging example](examples/with-access-logs).

```hcl
module "datadog_storage_management" {
  source  = "DataDog/storage-management-datadog/azurerm"
  version = "~> 1.0"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/my-rg/providers/Microsoft.Storage/storageAccounts/myappdata",
  ]

  # Enable access logging for prefix-level metrics
  enable_access_logging                     = true
  access_log_eventhub_authorization_rule_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/datadog-log-forwarding-rg/providers/Microsoft.EventHub/namespaces/datadog-eventhub-namespace/authorizationRules/RootManageSharedAccessKey"
  access_log_eventhub_name                  = "datadog-eventhub"
}
```

### Existing Setup Script Resources

If you already ran the Datadog setup script, it created the `datadog-storage-monitoring` container, the blob inventory policy, and a `Storage Blob Data Reader` role assignment for the Datadog service principal on the container. Terraform cannot create these while they exist, so import them before applying. Replace `myappdata` with your storage account name:

```bash
ACCOUNT_ID=/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/myappdata
CONTAINER_ID=$ACCOUNT_ID/blobServices/default/containers/datadog-storage-monitoring

terraform import 'module.datadog_storage_management.azapi_resource.inventory_container["myappdata"]' "$CONTAINER_ID"

terraform import 'module.datadog_storage_management.azapi_resource.inventory_policy["myappdata"]' \
  "$ACCOUNT_ID/inventoryPolicies/default"

ROLE_ASSIGNMENT_ID=$(az role assignment list --scope "$CONTAINER_ID" --role "Storage Blob Data Reader" \
  --assignee <datadog-app-registration-client-id> --query "[0].id" --output tsv)
terraform import 'module.datadog_storage_management.azurerm_role_assignment.datadog_inventory_reader["myappdata"]' \
  "$ROLE_ASSIGNMENT_ID"
```

### Many Subscriptions

`storage_account_ids` can mix storage accounts from different subscriptions. Every resource is addressed by its full Azure resource ID, which includes the subscription, so one `azurerm` provider and one module call are enough. You don't need a provider alias per subscription.

For large estates, generate the list instead of writing it by hand. The [multi-subscription example](examples/multi-subscription) uses Azure Resource Graph to find every storage account tagged `datadog-storage-management=enabled` under a management group:

```hcl
module "datadog_storage_management" {
  source  = "DataDog/storage-management-datadog/azurerm"
  version = "~> 1.0"

  datadog_app_registration_client_id = "11111111-1111-1111-1111-111111111111"
  storage_account_ids                = [for account in data.azapi_resource_action.storage_accounts.output.data : account.id]
}
```

Recommendations for thousands of subscriptions:

- **Opt in with a tag**: Only configure tagged storage accounts, because the module replaces each account's blob inventory policy and, with `manage_inventory_retention`, its lifecycle rules.
- **Split state**: Use one Terraform state per management group or business unit, with at most 1000 storage accounts each. To split one large management group, the example shards it by subscription ID prefix. Each storage account adds 4-5 resources, and smaller states plan faster and contain failures.
- **Throttling**: Azure limits management requests per subscription. If you see `429` errors, lower the concurrency with `terraform apply -parallelism=5`.

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5 |
| azapi | >= 2.0 |
| azurerm | >= 4.9 |
| azuread | >= 3.0 |
| datadog | >= 3.86 |

## Variables

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `datadog_app_registration_client_id` | Client ID of the App Registration used by the Datadog Azure integration | `string` | n/a | yes |
| `storage_account_ids` | Resource IDs of the storage accounts to enable Storage Management on | `list(string)` | n/a | yes |
| `inventory_container_name` | Container created in each storage account to receive inventory reports | `string` | `"datadog-storage-monitoring"` | no |
| `manage_inventory_retention` | Delete inventory reports after 3 days (WARNING: overwrites all existing lifecycle management rules) | `bool` | `false` | no |
| `enable_access_logging` | Send blob access logs to the Datadog log forwarder for prefix-level metrics | `bool` | `false` | no |
| `access_log_eventhub_authorization_rule_id` | Event Hub namespace authorization rule ID used to send access logs | `string` | `""` | no |
| `access_log_eventhub_name` | Event Hub that the Datadog log forwarder reads | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| `inventory_container_ids` | Map of storage account name to inventory container resource ID |

## Resources Created

| Resource | Description | Created when |
|----------|-------------|--------------|
| `azapi_resource` (container) | Inventory destination container per storage account | Always |
| `azapi_resource` (inventory policy) | Daily blob inventory policy per storage account | Always |
| `azurerm_role_assignment` | `Storage Blob Data Reader` for the Datadog App Registration on the inventory container | Always |
| `datadog_cloud_inventory_sync_config` | Registers the inventory location with Datadog | Always |
| `azurerm_storage_management_policy` | Deletes inventory reports after 3 days | `manage_inventory_retention = true` |
| `azapi_resource` (diagnostic setting) | Sends blob access logs to the Datadog log forwarder Event Hub, per storage account | `enable_access_logging = true` |

## Inventory Policy

Each storage account gets an inventory rule with these settings, matching the Datadog setup script:

| Setting | Value |
|---------|-------|
| Format / schedule / object type | CSV, daily, blob |
| Blob types | Block, append and page blobs |
| Include | Blob versions and snapshots |
| Exclude prefix | `inventory_container_name` |
| Schema fields | `Name`, `Creation-Time`, `AccessTier`, `Last-Modified`, `LastAccessTime`, `Content-Length`, `ServerEncrypted`, `VersionId`, `IsCurrentVersion`, `BlobType`, `AccessTierInferred`, `Snapshot` |

## Limitations

- **Blob Inventory Overwrites**: Azure allows one blob inventory policy per storage account. **This module replaces any existing blob inventory rules** on each storage account.
- **Lifecycle Management Overwrites**: Azure allows one lifecycle management policy per storage account. If `manage_inventory_retention = true`, **this module replaces ALL existing lifecycle management rules** on each storage account. Only enable it on storage accounts with no other lifecycle rules.
- **Access Logging Region**: Azure only sends diagnostic logs to an Event Hub in the same region as the storage account. For storage accounts in several regions, call the module once per region.
- **Access Logging Destinations**: The module adds a `datadog-storage-management` diagnostic setting on each blob service and keeps existing ones. Azure allows up to 5 diagnostic settings per resource, and rejects a setting that sends the same log category to the same Event Hub as an existing one.
- **Single Tenant**: The Datadog App Registration and all storage accounts must be in the tenant that Terraform authenticates to.
- **Role Assignment Propagation**: Azure role assignments can take a few minutes to take effect. Datadog may report access errors until then.
- **Time to Data**: Azure generates the first inventory report within 24-48 hours. Storage Management metrics appear after that.

> **Note**: Inventory configurations are managed by Terraform, not Datadog. This ensures no state drift between Terraform and Datadog's API.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening an issue or a pull request. If you use an AI code assistant, point it to [AGENTS.md](AGENTS.md).

## License

See [LICENSE](LICENSE) for details.
