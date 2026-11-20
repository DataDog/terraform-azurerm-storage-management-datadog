# Multi-Subscription Example

This example enables Datadog Storage Management on storage accounts across many subscriptions, without a provider block per subscription.

## How It Works

1. An [Azure Resource Graph](https://learn.microsoft.com/azure/governance/resource-graph/overview) query finds every storage account tagged `datadog-storage-management=enabled` in all subscriptions under one management group.
2. The resulting resource IDs are passed to a single module call. Each resource is created in the storage account's own subscription, because Azure resource IDs include the subscription.

New storage accounts are picked up on the next `terraform apply` after they are tagged.

## Prerequisites

1. Existing Datadog Azure integration using an App Registration, covering the subscriptions you want to monitor
2. Storage accounts tagged `datadog-storage-management=enabled`
3. Datadog API and App keys
4. Azure credentials that can:
   - Read resources in every subscription under the management group (for example `Reader` on the management group)
   - Manage the storage accounts and create role assignments in those subscriptions

## Usage

```bash
# Tag a storage account to opt it in
az tag update --operation merge --tags datadog-storage-management=enabled \
  --resource-id /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>

az login

export DD_API_KEY="your-api-key"
export DD_APP_KEY="your-app-key"
export DD_HOST="https://api.datadoghq.com"  # Your Datadog site, e.g. https://api.datadoghq.eu

terraform init
terraform plan
terraform apply
```

## Scaling

- **1000 accounts per state**: Resource Graph returns at most 1000 rows per request. The example fails at plan time if more accounts match, so nothing is skipped silently. Split larger estates into one Terraform state per child management group, or shard one management group with `subscription_id_prefix` (below).
- **Smaller states are faster**: Each storage account adds 4-5 resources, so 1000 accounts is about 5000 resources in one state. Splitting into states of a few hundred accounts keeps plans fast and limits the impact of a single failure.
- **Throttling**: Azure limits management requests per subscription. If you see `429` errors, lower the concurrency with `terraform apply -parallelism=5`.

## Sharding a Large Management Group

If one management group has more than 1000 opted-in storage accounts, set `subscription_id_prefix` to split it into several Terraform states. Each state uses the same code with a different prefix:

| Prefix length | States | Example values |
|---------------|--------|----------------|
| 1 character | 16 | `"0"`, `"1"`, ... `"f"` |
| 2 characters | 256 | `"00"`, `"01"`, ... `"ff"` |

Each state only manages subscriptions whose ID starts with its prefix. Subscription IDs never change, so a storage account always stays in the same state. Moving an account between states would destroy and recreate its resources.

Shards balance **subscriptions**, not storage accounts. A shard that contains a few very large subscriptions can hold many more accounts than the others. If one shard passes 1000 accounts, plan fails for that shard and nothing is changed.

To split only that shard, for example `"7"`, replace its state with 16 states `"70"` to `"7f"` and leave the other shards as they are. Moving the accounts between states would otherwise destroy and recreate their resources, so move them without changes:

1. In the old `"7"` state, run `terraform state rm module.datadog_storage_management` so Terraform forgets the resources without deleting them.
2. In each new state, add [`import` blocks](https://developer.hashicorp.com/terraform/language/import) for its accounts' resources, then run `terraform plan` and confirm it shows only imports.

Pick a prefix length that leaves headroom up front to avoid re-sharding later.
