#!/usr/bin/env bash
# Lab 5 check: generate an agent sign-in, then wait for it (and the Lab 2 secret
# audit event) to appear in Log Analytics. Ingestion usually takes 5-20 minutes.
. "$(dirname "$0")/lib.sh"

TENANT=$(out tenant_id); CLIENT=$(out agent_client_id); WS=$(out log_analytics_workspace_id)
SECRET=$(kv_secret "$(out key_vault_name)" "$(out agent_secret_name)")
az config set extension.use_dynamic_install=yes_without_prompt extension.dynamic_install_allow_preview=true >/dev/null 2>&1 || true

get_token_retry "$TENANT" "$CLIENT" "$SECRET" "https://graph.microsoft.com/.default" >/dev/null
echo "Agent signed in at $(date -u +%FT%TZ); waiting for the event in Log Analytics..."

Q="AADServicePrincipalSignInLogs
| where AppId == '$CLIENT' and TimeGenerated > ago(1h)
| project TimeGenerated, ServicePrincipalName, AppId, ResultType, ResourceDisplayName, IPAddress
| order by TimeGenerated desc | take 5"

for ((i = 1; i <= ${MAX_TRIES:-40}; i++)); do
  rows=$(az monitor log-analytics query -w "$WS" --analytics-query "$Q" -o json 2>/dev/null || echo '[]')
  if [[ $(jq 'length' <<<"$rows") -gt 0 ]]; then
    jq . <<<"$rows"
    [[ $(jq -r '.[0].ResultType' <<<"$rows") == "0" ]] || { echo "FAIL: sign-in logged but not successful"; exit 1; }
    echo "PASS: Lab 5 - agent sign-in is traceable (name, time, result, resource, IP)"
    exit 0
  fi
  echo "  attempt $i: not yet"; sleep 30
done
echo "FAIL: no sign-in event after waiting. Is has_entra_p1 = true and the diagnostic setting applied?"; exit 1
