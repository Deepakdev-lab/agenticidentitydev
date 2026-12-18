variable "prefix" {
  description = "Name prefix for every lab resource."
  type        = string
  default     = "lab"
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "owner_tag" {
  description = "Owner recorded on resources; used by the inventory script."
  type        = string
  default     = "deepak"
}

# ---- Licence feature flags (see README) -------------------------------------
variable "has_entra_p1" {
  description = "Tenant has Entra ID P1+: enables group-to-app assignment and sign-in log export."
  type        = bool
  default     = false
}

variable "has_entra_p2" {
  description = "Tenant has Entra ID P2/Governance: enables PIM for Groups (just-in-time)."
  type        = bool
  default     = false
}

# ---- Lab 1 ------------------------------------------------------------------
variable "agent_user_facing" {
  description = "true = OIDC with redirect URI and ID tokens. false = background agent (client credentials only)."
  type        = bool
  default     = false
}

variable "agent_redirect_uri" {
  type    = string
  default = "https://localhost:8443/auth/callback"
}

variable "graph_app_roles" {
  description = "Microsoft Graph application permissions granted to the agent (keep minimal)."
  type        = list(string)
  default     = ["User.Read.All"]
}

# ---- Lab 2 ------------------------------------------------------------------
variable "issue_secret" {
  description = "Set false to REVOKE: removes the secret from Entra ID and Key Vault."
  type        = bool
  default     = true
}

variable "agent_enabled" {
  description = "Set false to disable the agent's service principal (blocks new tokens immediately)."
  type        = bool
  default     = true
}

variable "secret_lifetime_hours" {
  description = "Secret lifetime. 2160h = 90 days. Policy (policy/) rejects > 2160h."
  type        = number
  default     = 2160
}

variable "secret_rotation_days" {
  description = "A new secret is issued when this many days have passed (must be < lifetime)."
  type        = number
  default     = 60
}

# ---- Lab 3 ------------------------------------------------------------------
variable "pim_eligible_user_object_id" {
  description = "Object ID of a human who becomes PIM-eligible for the group (needs has_entra_p2). Empty = skip."
  type        = string
  default     = ""
}

variable "pim_eligibility_duration" {
  type    = string
  default = "P30D"
}

# ---- Lab 4 ------------------------------------------------------------------
variable "deploy_model" {
  description = "Also deploy a model in the Foundry account (costs money; names/versions change over time)."
  type        = bool
  default     = false
}

variable "model_name" {
  type    = string
  default = "gpt-4o-mini"
}

variable "model_version" {
  type    = string
  default = "2024-07-18"
}

variable "create_shadow_example" {
  description = "Create a second, untagged AI account so the inventory has a shadow agent to find."
  type        = bool
  default     = true
}
