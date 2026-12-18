#!/usr/bin/env bash
# Lab 1 check: the agent can authenticate with client credentials and the token
# identifies the agent (client credentials, v2 token, this tenant).
. "$(dirname "$0")/lib.sh"

TENANT=$(out tenant_id); CLIENT=$(out agent_client_id)
SECRET=$(kv_secret "$(out key_vault_name)" "$(out agent_secret_name)")

resp=$(get_token_retry "$TENANT" "$CLIENT" "$SECRET" "https://graph.microsoft.com/.default")
claims=$(jwt_payload "$(jq -r .access_token <<<"$resp")")

echo "$claims" | jq '{aud, appid, azp, tid, idtyp, roles}'
[[ $(jq -r '.appid // .azp' <<<"$claims") == "$CLIENT" ]] || { echo "FAIL: appid mismatch"; exit 1; }
[[ $(jq -r .tid <<<"$claims") == "$TENANT" ]]            || { echo "FAIL: wrong tenant"; exit 1; }
echo "PASS: Lab 1 - agent authenticates as itself in the lab tenant"
