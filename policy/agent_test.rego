package main

import rego.v1

pw(h) := {"resource_changes": [{
	"address": "azuread_application_password.x", "type": "azuread_application_password", "name": "x",
	"change": {"actions": ["create"], "after": {"end_date_relative": h}, "after_unknown": {}},
}]}

test_secret_90_days_ok if {
	count(deny) == 0 with input as pw("2160h")
}

test_secret_too_long_denied if {
	count(deny) == 1 with input as pw("17520h")
}

test_forbidden_graph_role_denied if {
	i := {"resource_changes": [{
		"address": "azuread_application.a", "type": "azuread_application", "name": "a",
		"change": {"actions": ["create"], "after": {
			"sign_in_audience": "AzureADMyOrg",
			"required_resource_access": [{"resource_access": [{"type": "Role", "id": "19dbc75e-c2e2-444c-a770-ec69d8559fc7"}]}],
		}},
	}]}
	count(deny) == 1 with input as i
}

test_ownerless_ai_account_denied if {
	i := {"resource_changes": [{
		"address": "azurerm_cognitive_account.foundry", "type": "azurerm_cognitive_account", "name": "foundry",
		"change": {"actions": ["create"], "after": {"tags": {}}},
	}]}
	count(deny) == 1 with input as i
}

test_shadow_example_exempt if {
	i := {"resource_changes": [{
		"address": "azurerm_cognitive_account.shadow", "type": "azurerm_cognitive_account", "name": "shadow",
		"change": {"actions": ["create"], "after": {"tags": {}}},
	}]}
	count(deny) == 0 with input as i
}

test_multi_tenant_denied if {
	i := {"resource_changes": [{
		"address": "azuread_application.a", "type": "azuread_application", "name": "a",
		"change": {"actions": ["create"], "after": {"sign_in_audience": "AzureADandPersonalMicrosoftAccount", "required_resource_access": []}},
	}]}
	count(deny) == 1 with input as i
}
