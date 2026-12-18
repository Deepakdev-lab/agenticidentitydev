#!/usr/bin/env bash
# Lab 2 check, run AFTER applying with -var agent_enabled=false (or issue_secret=false).
# New token requests must fail. Tokens issued earlier stay valid until they expire,
# so for a true revocation test grab a token BEFORE revoking (see lab2-revoke.yml).
. "$(dirname "$0")/lib.sh"

TENANT=$(out tenant_id); CLIENT=$(out agent_client_id)
SECRET="${AGENT_SECRET:?AGENT_SECRET must be provided (read it from Key Vault before revoking)}"

resp=$(get_token "$TENANT" "$CLIENT" "$SECRET" "https://graph.microsoft.com/.default")
if jq -e '.access_token' >/dev/null <<<"$resp"; then
  echo "FAIL: token was still issued after revocation"; exit 1
fi
echo "Rejected with: $(jq -r '.error_description' <<<"$resp" | head -1)"
echo "PASS: Lab 2 - new tokens are refused after revocation"
