# ================= Lab 2: issue, rotate and revoke credentials ================

resource "random_string" "kv" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "lab" {
  name     = "rg-${var.prefix}-agentic-identity"
  location = var.location
  tags     = local.tags
}

resource "azurerm_key_vault" "lab" {
  name                       = "kv-${var.prefix}-${random_string.kv.result}"
  location                   = azurerm_resource_group.lab.location
  resource_group_name        = azurerm_resource_group.lab.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false # lab only: lets destroy fully clean up
  soft_delete_retention_days = 7
  tags                       = local.tags
}

resource "azurerm_role_assignment" "deployer_kv" {
  scope                = azurerm_key_vault.lab.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# RBAC assignments take a while to propagate.
resource "time_sleep" "kv_rbac" {
  depends_on      = [azurerm_role_assignment.deployer_kv]
  create_duration = "60s"
}

# Rotation: a new secret is created when time_rotating fires. create_before_destroy
# keeps the old secret valid until the new one is in Key Vault (overlap window).
resource "time_rotating" "agent_secret" {
  rotation_days = var.secret_rotation_days
}

resource "azuread_application_password" "agent" {
  count          = var.issue_secret ? 1 : 0
  application_id = azuread_application.agent.id
  display_name   = "terraform-rotating"

  end_date_relative = "${var.secret_lifetime_hours}h"

  rotate_when_changed = {
    rotation = time_rotating.agent_secret.id
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "azurerm_key_vault_secret" "agent" {
  count        = var.issue_secret ? 1 : 0
  name         = "${var.prefix}-agent-01-client-secret"
  value        = azuread_application_password.agent[0].value
  key_vault_id = azurerm_key_vault.lab.id
  content_type = "entra-client-secret"
  tags         = local.tags

  depends_on = [time_sleep.kv_rbac]
}
