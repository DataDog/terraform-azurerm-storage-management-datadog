# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

################################################################################
# Required Variables
################################################################################

variable "datadog_app_registration_client_id" {
  description = "Client ID of the existing App Registration used by the Datadog Azure integration. It is granted read access to the inventory container."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.datadog_app_registration_client_id))
    error_message = "datadog_app_registration_client_id must be a GUID."
  }
}

variable "storage_account_ids" {
  description = "Resource IDs of the storage accounts to enable Storage Management on, e.g. /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>."
  type        = list(string)

  validation {
    condition = alltrue([
      for id in var.storage_account_ids :
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.Storage/storageAccounts/[^/]+$", id))
    ])
    error_message = "Each entry must be a storage account resource ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>."
  }
}

################################################################################
# Optional Variables
################################################################################

variable "inventory_container_name" {
  description = "Name of the container created in each storage account to receive blob inventory reports."
  type        = string
  default     = "datadog-storage-monitoring"

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.inventory_container_name)) && length(var.inventory_container_name) >= 3 && length(var.inventory_container_name) <= 63
    error_message = "inventory_container_name must be 3-63 characters of lowercase letters, numbers and single hyphens, starting and ending with a letter or number."
  }
}

variable "manage_inventory_retention" {
  description = "Create a lifecycle management policy that deletes inventory reports after 3 days. WARNING: This overwrites ALL existing lifecycle management rules on each storage account."
  type        = bool
  default     = false
}

################################################################################
# Access Logging Variables (Optional)
################################################################################

variable "enable_access_logging" {
  description = "Send blob access logs (StorageRead, StorageWrite, StorageDelete) from each storage account to an Event Hub read by the Datadog log forwarder, for prefix-level metrics."
  type        = bool
  default     = false
}

variable "access_log_eventhub_authorization_rule_id" {
  description = "Resource ID of the Event Hub namespace authorization rule used to send access logs, e.g. /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.EventHub/namespaces/<namespace>/authorizationRules/<rule>. Required if enable_access_logging is true."
  type        = string
  default     = ""

  validation {
    condition = var.access_log_eventhub_authorization_rule_id == "" || can(regex(
      "(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.EventHub/namespaces/[^/]+/authorizationRules/[^/]+$",
      var.access_log_eventhub_authorization_rule_id
    ))
    error_message = "access_log_eventhub_authorization_rule_id must be an Event Hub namespace authorization rule ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.EventHub/namespaces/<namespace>/authorizationRules/<rule>."
  }
}

variable "access_log_eventhub_name" {
  description = "Name of the Event Hub, in the namespace of access_log_eventhub_authorization_rule_id, that the Datadog log forwarder reads. Required if enable_access_logging is true."
  type        = string
  default     = ""
}
