terraform {
  required_version = ">= 1.15.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}

  # azurerm 4.x needs a subscription ID. If this is null, the provider reads the
  # ARM_SUBSCRIPTION_ID environment variable (see README, step 2).
  subscription_id = var.subscription_id
}
