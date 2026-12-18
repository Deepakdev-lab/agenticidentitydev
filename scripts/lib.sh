#!/usr/bin/env bash
# Shared helpers. Expects `terraform output -json` saved at $TF_OUT (default: tf-output.json).
set -euo pipefail

TF_OUT="${TF_OUT:-tf-output.json}"
out() { jq -r ".$1.value" "$TF_OUT"; }

# Request a client-credentials token. Prints the response JSON.
get_token() { # tenant client_id secret scope
  curl -sS -X POST "https://login.microsoftonline.com/$1/oauth2/v2.0/token" \
    --data-urlencode "grant_type=client_credentials" \
    --data-urlencode "client_id=$2" \
    --data-urlencode "client_secret=$3" \
    --data-urlencode "scope=$4"
}

# Decode a JWT payload.
jwt_payload() {
  local p; p=$(cut -d. -f2 <<<"$1" | tr '_-' '/+')
  while (( ${#p} % 4 )); do p="$p="; done
  base64 -d <<<"$p" 2>/dev/null
}

# Secret propagation to Entra can lag; retry until a token is issued.
get_token_retry() { # tenant client_id secret scope [tries]
  local tries="${5:-12}" resp
  for ((i = 1; i <= tries; i++)); do
    resp=$(get_token "$1" "$2" "$3" "$4")
    if jq -e '.access_token' >/dev/null <<<"$resp"; then echo "$resp"; return 0; fi
    sleep 10
  done
  echo "$resp"; return 1
}

kv_secret() { az keyvault secret show --vault-name "$1" --name "$2" --query value -o tsv; }
