# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

data "azurerm_client_config" "current" {}

# Service principal of the App Registration used by the Datadog Azure integration.
data "azuread_service_principal" "datadog" {
  client_id = var.datadog_app_registration_client_id
}
