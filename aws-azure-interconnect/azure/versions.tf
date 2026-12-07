terraform {
  required_version = ">= 1.15.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

# Service Principal authentication configuration
# Set these variables or use environment variables (ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID, ARM_SUBSCRIPTION_ID)
provider "azurerm" {
  features {}

  # Subscription ID - can be set via variable or ARM_SUBSCRIPTION_ID env var
  subscription_id = var.subscription_id

  # Service Principal credentials - can be set via variables or env vars
  # Environment variables: ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID
  client_id       = var.client_id
  client_secret   = var.client_secret
  tenant_id       = var.tenant_id

  # Optional: Use Azure CLI credentials if no SP is configured
  # use_cli = var.client_id == null && var.client_secret == null
}
