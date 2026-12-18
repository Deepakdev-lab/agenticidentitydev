#!/usr/bin/env bash
# Lab 3 check: agent-01 (has the Agent.Read app role) gets a token for the API with
# the role claim; agent-02 (no role) is refused.
. "$(dirname "$0")/lib.sh"

TENANT=$(out tenant_id); API=$(out api_client_id); KV=$(out key_vault_name)
SCOPE="api://$API/.default"

A_SECRET=$(kv_secret "$KV" "$(out agent_secret_name)")
resp=$(get_token_retry "$TENANT" "$(out agent_client_id)" "$A_SECRET" "$SCOPE")
roles=$(jwt_payload "$(jq -r .access_token <<<"$resp")" | jq -c '.roles')
echo "agent-01 roles: $roles"
jq -e 'index("Agent.Read")' <<<"$roles" >/dev/null || { echo "FAIL: agent-01 missing Agent.Read"; exit 1; }

B_SECRET=$(kv_secret "$KV" "$(out agent_b_secret_name)")
sleep 20 # let agent-02's new secret propagate so a failure is about the role, not the secret
resp=$(get_token "$TENANT" "$(out agent_b_client_id)" "$B_SECRET" "$SCOPE")
if jq -e '.access_token' >/dev/null <<<"$resp"; then
  echo "FAIL: agent-02 (no role) received a token"; exit 1
fi
echo "agent-02 refused: $(jq -r '.error_description' <<<"$resp" | head -1)"
echo "PASS: Lab 3 - agent-to-agent access limited to the assigned role"
