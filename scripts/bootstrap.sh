#!/usr/bin/env bash
# ONE-TIME manual bootstrap, run by a human with Global Administrator (or equivalent)
# and Owner on the subscription, in a LAB tenant. Creates:
#   - a Terraform state storage account
#   - a deployer app registration with GitHub OIDC federated credentials (no secrets)
#   - the Graph/Azure permissions the pipeline needs
# Usage: GH_REPO=Deepakdev-lab/agenticidentitydev ./scripts/bootstrap.sh
set -euo pipefail

GH_REPO="${GH_REPO:?set GH_REPO=owner/repo}"
LOCATION="${LOCATION:-eastus}"
SUB=$(az account show --query id -o tsv)
TENANT=$(az account show --query tenantId -o tsv)
RG="rg-tfstate-agentic"
SA="sttfstate$(openssl rand -hex 4)"
GRAPH=00000003-0000-0000-c000-000000000000

echo "== State backend"
az group create -n "$RG" -l "$LOCATION" -o none
az storage account create -n "$SA" -g "$RG" -l "$LOCATION" --sku Standard_LRS \
  --allow-blob-public-access false --min-tls-version TLS1_2 -o none
az storage container create -n tfstate --account-name "$SA" --auth-mode login -o none

echo "== Deployer app + federated credentials"
APP_ID=$(az ad app create --display-name lab-terraform-deployer --query appId -o tsv)
az ad sp create --id "$APP_ID" -o none
for pair in "main:ref:refs/heads/main" "pr:pull_request" "env-lab:environment:lab"; do
  name=${pair%%:*}; subject="repo:${GH_REPO}:${pair#*:}"
  az ad app federated-credential create --id "$APP_ID" --parameters "{
    \"name\":\"gh-$name\",\"issuer\":\"https://token.actions.githubusercontent.com\",
    \"subject\":\"$subject\",\"audiences\":[\"api://AzureADTokenExchange\"]}" -o none
done

echo "== Graph application permissions (verify IDs in your tenant before consenting)"
# Application.ReadWrite.All, Group.ReadWrite.All, AppRoleAssignment.ReadWrite.All,
# PrivilegedAccess.ReadWrite.AzureADGroup, User.Read.All, Directory.Read.All
for id in 1bfefb4e-e0b5-418b-a88f-73c46d2cc8e8 62a82d76-70ea-41e2-9197-370581804d09 \
          06b708a9-e830-4db3-a914-8e69da51d44f 2f6817f8-7b12-4f0f-bc18-eeaf60705a9e \
          df021288-bdef-4463-88db-98f22de89214 7ab1d382-f21e-4acd-a863-ba3e13f7da61; do
  az ad app permission add --id "$APP_ID" --api "$GRAPH" --api-permissions "$id=Role" -o none
done
sleep 15
az ad app permission admin-consent --id "$APP_ID"

echo "== Azure RBAC"
SP_OBJ=$(az ad sp show --id "$APP_ID" --query id -o tsv)
for role in "Contributor" "User Access Administrator"; do
  az role assignment create --assignee-object-id "$SP_OBJ" --assignee-principal-type ServicePrincipal \
    --role "$role" --scope "/subscriptions/$SUB" -o none
done
az role assignment create --assignee-object-id "$SP_OBJ" --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" \
  --scope "/subscriptions/$SUB/resourceGroups/$RG/providers/Microsoft.Storage/storageAccounts/$SA" -o none

cat <<OUT

Done. In GitHub: Settings > Secrets and variables > Actions > Variables, add:
  AZURE_CLIENT_ID        = $APP_ID
  AZURE_TENANT_ID        = $TENANT
  AZURE_SUBSCRIPTION_ID  = $SUB
  TFSTATE_RG             = $RG
  TFSTATE_SA             = $SA
Then create an Environment named "lab" with required reviewers (your HITL approval gate).

Manual follow-ups if you use them:
  - has_entra_p1 = true  : the Entra diagnostic setting needs the deployer to hold the
                           Entra role "Security Administrator" (and Azure "Monitoring Contributor").
  - has_entra_p2 = true  : PIM for Groups needs P2/Governance licences.
OUT
