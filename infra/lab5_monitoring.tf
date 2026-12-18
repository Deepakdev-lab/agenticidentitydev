# ======================== Lab 5: audit events and checks ======================

resource "azurerm_log_analytics_workspace" "lab" {
  name                = "${var.prefix}-agent-logs"
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Tenant-wide Entra diagnostic setting (needs Entra ID P1 and a privileged caller).
# Agents using client credentials are service principals, so their sign-ins land
# in AADServicePrincipalSignInLogs, NOT SigninLogs. AuditLogs records the secret
# add/delete events from Lab 2.
resource "azurerm_monitor_aad_diagnostic_setting" "entra" {
  count                      = var.has_entra_p1 ? 1 : 0
  name                       = "${var.prefix}-entra-to-law"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.lab.id

  enabled_log {
    category = "ServicePrincipalSignInLogs"
  }
  enabled_log {
    category = "AuditLogs"
  }
  enabled_log {
    category = "SignInLogs"
  }
}
