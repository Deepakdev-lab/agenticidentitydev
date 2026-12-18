terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
    time    = { source = "hashicorp/time", version = "~> 0.12" }
  }

  # Partial config: values are supplied with -backend-config in CI
  # (see .github/workflows and scripts/bootstrap.sh).
  backend "azurerm" {}
}

# Auth comes from the environment: ARM_USE_OIDC, ARM_CLIENT_ID, ARM_TENANT_ID,
# ARM_SUBSCRIPTION_ID (set by the workflows). Locally, `az login` works too.
provider "azuread" {}

provider "azurerm" {
  features {}
}
