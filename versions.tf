# Unless explicitly stated otherwise all files in this repository are licensed under the Apache 2.0 License.
# This product includes software developed at Datadog (https://www.datadoghq.com/) Copyright 2026 Datadog, Inc.

terraform {
  required_version = ">= 1.5"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.9"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0"
    }
    datadog = {
      source  = "DataDog/datadog"
      version = ">= 3.86"
    }
  }
}
