package main

import rego.v1

# Policy-as-code checks run by Conftest against `terraform show -json tfplan`.

max_secret_hours := 2160 # 90 days

# Microsoft Graph application permissions an agent must never request.
# (Role IDs of Directory.ReadWrite.All, RoleManagement.ReadWrite.Directory,
#  Application.ReadWrite.All, Directory.Read.All - verify against Microsoft docs.)
forbidden_graph_roles := {
	"19dbc75e-c2e2-444c-a770-ec69d8559fc7",
	"9e3f62cf-ca93-4989-b6ce-bf83c28f9fe8",
	"1bfefb4e-e0b5-418b-a88f-73c46d2cc8e8",
	"7ab1d382-f21e-4acd-a863-ba3e13f7da61",
}

managed_changes contains rc if {
	some rc in input.resource_changes
	not "delete" in rc.change.actions
}

hours(s) := to_number(trim_suffix(s, "h"))

# 1. Secrets must have an explicit expiry of at most 90 days.
deny contains msg if {
	some rc in managed_changes
	rc.type == "azuread_application_password"
	not rc.change.after.end_date_relative
	not rc.change.after_unknown.end_date_relative
	msg := sprintf("%s: client secret must set end_date_relative (max %dh)", [rc.address, max_secret_hours])
}

deny contains msg if {
	some rc in managed_changes
	rc.type == "azuread_application_password"
	endswith(rc.change.after.end_date_relative, "h")
	hours(rc.change.after.end_date_relative) > max_secret_hours
	msg := sprintf("%s: secret lifetime %s exceeds %dh", [rc.address, rc.change.after.end_date_relative, max_secret_hours])
}

# 2. No over-privileged Graph application permissions.
deny contains msg if {
	some rc in managed_changes
	rc.type == "azuread_application"
	some rra in rc.change.after.required_resource_access
	some ra in rra.resource_access
	ra.type == "Role"
	ra.id in forbidden_graph_roles
	msg := sprintf("%s: forbidden Graph application permission %s", [rc.address, ra.id])
}

# 3. Every AI account must carry an owner tag (no ownerless agents), except
#    accounts explicitly marked as the shadow example.
deny contains msg if {
	some rc in managed_changes
	rc.type == "azurerm_cognitive_account"
	not endswith(rc.name, "shadow")
	not rc.change.after.tags.owner
	msg := sprintf("%s: AI account must have an 'owner' tag", [rc.address])
}

# 4. Key Vault must use RBAC authorization.
deny contains msg if {
	some rc in managed_changes
	rc.type == "azurerm_key_vault"
	rc.change.after.rbac_authorization_enabled != true
	msg := sprintf("%s: Key Vault must enable RBAC authorization", [rc.address])
}

# 5. Application apps must be single-tenant.
deny contains msg if {
	some rc in managed_changes
	rc.type == "azuread_application"
	rc.change.after.sign_in_audience != "AzureADMyOrg"
	msg := sprintf("%s: application must be single-tenant (AzureADMyOrg)", [rc.address])
}
