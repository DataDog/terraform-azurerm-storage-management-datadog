# Basic Example

This example demonstrates the minimal configuration for Datadog Storage Management on Azure.

## What This Creates

For each storage account:

- An inventory container (`datadog-storage-monitoring`)
- A daily Blob Inventory policy
- A `Storage Blob Data Reader` role assignment for the Datadog App Registration on the inventory container
- A lifecycle rule that deletes inventory reports after 3 days
- A Datadog registration of the inventory location

## Prerequisites

1. Existing Datadog Azure integration using an App Registration
2. Storage accounts to monitor
3. Datadog API and App keys
4. Azure credentials with permission to manage the storage accounts and create role assignments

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
