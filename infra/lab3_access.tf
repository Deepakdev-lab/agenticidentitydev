# ============ Lab 3: least privilege, on-behalf-of, agent-to-agent, JIT =======

resource "random_uuid" "api_scope" {}
resource "random_uuid" "api_role" {}

# Downstream API that the agents call.
resource "azuread_application" "api" {
  display_name     = "${var.prefix}-downstream-api"
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]

  api {
    requested_access_token_version = 2

    # Delegated scope: used for on-behalf-of (agent acts as the signed-in user).
    oauth2_permission_scope {
      id                         = random_uuid.api_scope.result
      value                      = "Agent.Read.AsUser"
      type                       = "User"
      admin_consent_display_name = "Read data as the signed-in user"
      admin_consent_description  = "Allows the agent to read data on behalf of the signed-in user."
      user_consent_display_name  = "Read your data via the agent"
      user_consent_description   = "Allows the agent to read your data on your behalf."
      enabled                    = true
    }
  }

  # Application role: used for agent-to-agent (no user involved).
  app_role {
    id                   = random_uuid.api_role.result
    allowed_member_types = ["Application"]
    display_name         = "Agent.Read"
    description          = "Agents with this role may read data from the API."
    value                = "Agent.Read"
    enabled              = true
  }
}

resource "azuread_application_identifier_uri" "api" {
  application_id = azuread_application.api.id
  identifier_uri = "api://${azuread_application.api.client_id}"
}

resource "azuread_service_principal" "api" {
  client_id                    = azuread_application.api.client_id
  owners                       = [data.azuread_client_config.current.object_id]
  app_role_assignment_required = true # callers need an explicit role
}

# Admin consent for the delegated scope (agent -> API on behalf of users).
resource "azuread_service_principal_delegated_permission_grant" "agent_to_api" {
  service_principal_object_id          = azuread_service_principal.agent.object_id
  resource_service_principal_object_id = azuread_service_principal.api.object_id
  claim_values                         = ["Agent.Read.AsUser"]
}

# Agent-to-agent: only agent-01 gets the Agent.Read role.
resource "azuread_app_role_assignment" "agent_to_api" {
  app_role_id         = random_uuid.api_role.result
  principal_object_id = azuread_service_principal.agent.object_id
  resource_object_id  = azuread_service_principal.api.object_id
}

# A second agent with NO role: the negative test (must be denied).
resource "azuread_application" "agent_b" {
  display_name     = "${var.prefix}-agent-02-norole"
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]
}

resource "azuread_service_principal" "agent_b" {
  client_id = azuread_application.agent_b.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

resource "azuread_application_password" "agent_b" {
  application_id    = azuread_application.agent_b.id
  display_name      = "terraform-lab-negative-test"
  end_date_relative = "720h" # 30 days
}

resource "azurerm_key_vault_secret" "agent_b" {
  name         = "${var.prefix}-agent-02-client-secret"
  value        = azuread_application_password.agent_b.value
  key_vault_id = azurerm_key_vault.lab.id
  content_type = "entra-client-secret"
  tags         = local.tags

  depends_on = [time_sleep.kv_rbac]
}

# ---- Group-based access (needs Entra ID P1) ---------------------------------
resource "azuread_group" "readers" {
  display_name     = "${var.prefix}-agent-readers"
  security_enabled = true
  owners           = [data.azuread_client_config.current.object_id]
}

resource "azuread_group_member" "agent" {
  group_object_id  = azuread_group.readers.object_id
  member_object_id = azuread_service_principal.agent.object_id
}

# Only this group may sign in to the agent app (users outside it are denied).
resource "azuread_app_role_assignment" "group_to_agent" {
  count               = var.has_entra_p1 ? 1 : 0
  app_role_id         = "00000000-0000-0000-0000-000000000000" # default access
  principal_object_id = azuread_group.readers.object_id
  resource_object_id  = azuread_service_principal.agent.object_id
}

# ---- Just-in-time access with PIM for Groups (needs Entra ID P2) ------------
# A HUMAN becomes eligible; they activate for a limited time. Service principals
# cannot activate PIM themselves.
resource "azuread_privileged_access_group_eligibility_schedule" "jit" {
  count           = var.has_entra_p2 && var.pim_eligible_user_object_id != "" ? 1 : 0
  group_id        = azuread_group.readers.object_id
  principal_id    = var.pim_eligible_user_object_id
  assignment_type = "member"
  duration        = var.pim_eligibility_duration
  justification   = "Lab: eligible, not permanent"
}
