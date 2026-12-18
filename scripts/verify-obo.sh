#!/usr/bin/env bash
# Lab 3 (optional): on-behalf-of exchange. Needs a lab test user WITHOUT MFA and a tenant
# where password sign-in (ROPC) is allowed. Skipped unless TEST_USER / TEST_PASSWORD are set.
# For anything beyond a throwaway lab tenant, do this step interactively instead.
. "$(dirname "$0")/lib.sh"

if [[ -z "${TEST_USER:-}" || -z "${TEST_PASSWORD:-}" ]]; then
  echo "SKIP: set TEST_USER and TEST_PASSWORD to run the OBO exchange"; exit 0
fi

TENANT=$(out tenant_id); AGENT=$(out agent_client_id); API=$(out api_client_id)
SECRET=$(kv_secret "$(out key_vault_name)" "$(out agent_secret_name)")

# 1) User token FOR the agent (stand-in for the interactive sign-in).
user=$(curl -sS -X POST "https://login.microsoftonline.com/$TENANT/oauth2/v2.0/token" \
  --data-urlencode grant_type=password --data-urlencode client_id="$AGENT" \
  --data-urlencode client_secret="$SECRET" --data-urlencode username="$TEST_USER" \
  --data-urlencode password="$TEST_PASSWORD" --data-urlencode "scope=api://$API/Agent.Read.AsUser")
UT=$(jq -r .access_token <<<"$user"); [[ "$UT" != null ]] || { echo "FAIL: $(jq -r .error_description <<<"$user")"; exit 1; }

# 2) On-behalf-of exchange.
obo=$(curl -sS -X POST "https://login.microsoftonline.com/$TENANT/oauth2/v2.0/token" \
  --data-urlencode grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer \
  --data-urlencode client_id="$AGENT" --data-urlencode client_secret="$SECRET" \
  --data-urlencode assertion="$UT" --data-urlencode requested_token_use=on_behalf_of \
  --data-urlencode "scope=https://graph.microsoft.com/User.Read")
OT=$(jq -r .access_token <<<"$obo"); [[ "$OT" != null ]] || { echo "FAIL: $(jq -r .error_description <<<"$obo")"; exit 1; }

claims=$(jwt_payload "$OT")
echo "$claims" | jq '{upn, oid, azp, scp}'
[[ $(jq -r .azp <<<"$claims") == "$AGENT" ]] || { echo "FAIL: azp is not the agent"; exit 1; }
jq -e '.upn // .preferred_username' <<<"$claims" >/dev/null || { echo "FAIL: no user identity in token"; exit 1; }
echo "PASS: Lab 3 - OBO token carries both the user (oid/upn) and the agent (azp)"
