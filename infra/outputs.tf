output "tenant_id" {
  value = data.azurerm_client_config.current.tenant_id
}

output "agent_client_id" {
  value = azuread_application.agent.client_id
}

output "agent_b_client_id" {
  value = azuread_application.agent_b.client_id
}

output "api_client_id" {
  value = azuread_application.api.client_id
}

output "api_app_role" {
  value = "Agent.Read"
}

output "key_vault_name" {
  value = azurerm_key_vault.lab.name
}

output "agent_secret_name" {
  value = "${var.prefix}-agent-01-client-secret"
}

output "agent_b_secret_name" {
  value = "${var.prefix}-agent-02-client-secret"
}

output "resource_group" {
  value = azurerm_resource_group.lab.name
}

output "log_analytics_workspace_id" {
  description = "Workspace (customer) ID used by az monitor log-analytics query."
  value       = azurerm_log_analytics_workspace.lab.workspace_id
}

output "agent_user_facing" {
  value = var.agent_user_facing
}
