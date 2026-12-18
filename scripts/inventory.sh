#!/usr/bin/env bash
# Lab 4: build the governed-vs-shadow inventory -> inventory.csv
# Columns: name,platform,owner,risk,registered,has_entra_app,classification
# Sources: Azure AI accounts (Resource Graph) + lab agent apps in Entra ID.
# AWS Bedrock: append rows from `aws bedrock-agent list-agents` the same way.
set -euo pipefail
PREFIX="${PREFIX:-lab}"
OUT="${OUT:-inventory.csv}"
az config set extension.use_dynamic_install=yes_without_prompt >/dev/null 2>&1 || true

azure_rows=$(az graph query -q "
  resources
  | where type =~ 'microsoft.cognitiveservices/accounts'
  | where kind in~ ('AIServices','OpenAI')
  | project name, tags" --query 'data' -o json)

entra_rows=$(az ad sp list --all --filter "startswith(displayName,'${PREFIX}-agent')" \
  --query '[].{name:displayName, appId:appId, id:id}' -o json)

{
  echo "name,platform,owner,risk,registered,has_entra_app,classification"
  jq -r '.[] | [
      .name,
      (.tags.platform // "azure-ai"),
      (.tags.owner // ""),
      (.tags.risk // "unrated"),
      (.tags.registered // "no"),
      (if (.tags.entra_app // "") != "" then "yes" else "no" end)
    ] | @csv' <<<"$azure_rows" |
    while IFS= read -r line; do
      owner=$(cut -d, -f3 <<<"$line" | tr -d '"'); entra=$(cut -d, -f6 <<<"$line" | tr -d '"')
      cls=governed; { [[ -z "$owner" ]] || [[ "$entra" == no ]]; } && cls=shadow
      echo "$line,$cls"
    done

  jq -c '.[]' <<<"$entra_rows" | while IFS= read -r sp; do
    name=$(jq -r .name <<<"$sp"); id=$(jq -r .id <<<"$sp")
    owner=$(az ad sp owner list --id "$id" --query '[0].userPrincipalName' -o tsv 2>/dev/null || true)
    [[ -z "$owner" ]] && owner=$(az ad sp owner list --id "$id" --query '[0].displayName' -o tsv 2>/dev/null || true)
    cls=governed; [[ -z "$owner" ]] && cls=shadow
    printf '"%s","entra-app","%s","unrated","yes","yes",%s\n' "$name" "$owner" "$cls"
  done
} | tee "$OUT"

echo; echo "Shadow agents:"; awk -F, 'NR>1 && $NF=="shadow"{print " - "$1}' "$OUT"
