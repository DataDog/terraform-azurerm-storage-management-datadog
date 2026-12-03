# Example with Access Logging

This example demonstrates Storage Management with blob access logging enabled for prefix-level metrics.

## What This Creates

Everything from the [basic example](../basic), plus, for each storage account:

- A diagnostic setting on the blob service that sends `StorageRead`, `StorageWrite` and `StorageDelete` logs to the Event Hub read by the Datadog log forwarder

## Prerequisites

1. Everything from the basic example
2. The [Datadog log forwarder](https://docs.datadoghq.com/logs/guide/azure-manual-log-forwarding/) reading from an Event Hub in the same region as the storage accounts
3. Azure credentials that can create diagnostic settings on the storage accounts (for example `Monitoring Contributor`) and use the Event Hub namespace authorization rule (`Microsoft.EventHub/namespaces/authorizationRules/listkeys/action`)
4. The `Microsoft.Insights` resource provider registered in every subscription that has a storage account: `az provider register --namespace Microsoft.Insights --subscription <subscription-id>`

## Usage

```bash
# Azure credentials (one of these methods)
az login                                # Interactive setup
# OR
export ARM_TENANT_ID="your-tenant-id"
export ARM_CLIENT_ID="your-client-id"
export ARM_CLIENT_SECRET="your-client-secret"

# Datadog credentials
export DD_API_KEY="your-api-key"
export DD_APP_KEY="your-app-key"
export DD_HOST="https://api.datadoghq.com"  # Your Datadog site, e.g. https://api.datadoghq.eu

terraform init
terraform plan
terraform apply
```

## Inputs

| Name | Description |
|------|-------------|
| `datadog_app_registration_client_id` | Client ID of your Datadog integration App Registration |
| `storage_account_ids` | Resource IDs of the storage accounts to monitor |
| `manage_inventory_retention` | Delete inventory reports after 3 days |
| `enable_access_logging` | Send blob access logs to the Datadog log forwarder |
| `access_log_eventhub_authorization_rule_id` | Event Hub namespace authorization rule used to send the logs |
| `access_log_eventhub_name` | Event Hub that the Datadog log forwarder reads |

## Storage Accounts in Several Regions

Azure only sends diagnostic logs to an Event Hub in the same region as the storage account. If your storage accounts span regions, call the module once per region, each with that region's Event Hub and storage accounts.
