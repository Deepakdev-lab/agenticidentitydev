# ======================= Lab 4: agents to discover ============================
# Tags drive the inventory (scripts/inventory.sh): owner, platform, risk,
# registered, entra_app. The "shadow" account deliberately has none of them.

resource "random_string" "ai" {
  length  = 5
  upper   = false
  special = false
}

resource "azurerm_cognitive_account" "foundry" {
  name                  = "ai-${var.prefix}-governed-${random_string.ai.result}"
  location              = azurerm_resource_group.lab.location
  resource_group_name   = azurerm_resource_group.lab.name
  kind                  = "AIServices"
  sku_name              = "S0"
  custom_subdomain_name = "ai-${var.prefix}-governed-${random_string.ai.result}"

  identity {
    type = "SystemAssigned"
  }

  tags = merge(local.tags, {
    platform   = "azure-ai-foundry"
    risk       = "medium"
    registered = "yes"
    entra_app  = azuread_application.agent.client_id
  })
}

resource "azurerm_cognitive_deployment" "model" {
  count                = var.deploy_model ? 1 : 0
  name                 = "${var.prefix}-model"
  cognitive_account_id = azurerm_cognitive_account.foundry.id

  model {
    format  = "OpenAI"
    name    = var.model_name
    version = var.model_version
  }

  sku {
    name     = "Standard"
    capacity = 1
  }
}

resource "azurerm_cognitive_account" "shadow" {
  count                 = var.create_shadow_example ? 1 : 0
  name                  = "ai-${var.prefix}-shadow-${random_string.ai.result}"
  location              = azurerm_resource_group.lab.location
  resource_group_name   = azurerm_resource_group.lab.name
  kind                  = "AIServices"
  sku_name              = "S0"
  custom_subdomain_name = "ai-${var.prefix}-shadow-${random_string.ai.result}"

  # No owner, no Entra app, not registered => should be flagged as shadow.
  tags = { managed_by = "terraform" }
}
