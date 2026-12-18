# ============================ Lab 1: register agent ===========================

data "azuread_client_config" "current" {}
data "azurerm_client_config" "current" {}

data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

locals {
  tags = {
    owner      = var.owner_tag
    managed_by = "terraform"
    purpose    = "agentic-identity-lab"
  }
}

resource "azuread_application" "agent" {
  display_name     = "${var.prefix}-agent-01"
  sign_in_audience = "AzureADMyOrg" # single tenant
  owners           = [data.azuread_client_config.current.object_id]
  notes            = "Lab agent. Owner: ${var.owner_tag}"

  # OIDC settings only apply to a user-facing agent.
  dynamic "web" {
    for_each = var.agent_user_facing ? [1] : []
    content {
      redirect_uris = [var.agent_redirect_uri]
      implicit_grant {
        id_token_issuance_enabled = true
      }
    }
  }

  # Application (Role) permissions on Microsoft Graph.
  required_resource_access {
    resource_app_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
    dynamic "resource_access" {
      for_each = var.graph_app_roles
      content {
        id   = data.azuread_service_principal.msgraph.app_role_ids[resource_access.value]
        type = "Role"
      }
    }
  }

  # Delegated permission to the downstream API, used for on-behalf-of (Lab 3).
  required_resource_access {
    resource_app_id = azuread_application.api.client_id
    resource_access {
      id   = random_uuid.api_scope.result
      type = "Scope"
    }
  }
}

resource "azuread_service_principal" "agent" {
  client_id                    = azuread_application.agent.client_id
  owners                       = [data.azuread_client_config.current.object_id]
  account_enabled              = var.agent_enabled
  app_role_assignment_required = var.has_entra_p1
  tags                         = ["lab", "agent"]
}

# Admin consent for the Graph application permissions.
resource "azuread_app_role_assignment" "agent_graph" {
  for_each            = toset(var.graph_app_roles)
  app_role_id         = data.azuread_service_principal.msgraph.app_role_ids[each.value]
  principal_object_id = azuread_service_principal.agent.object_id
  resource_object_id  = data.azuread_service_principal.msgraph.object_id
}
