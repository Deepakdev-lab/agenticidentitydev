# Agentic AI identity lab (Terraform + GitHub Actions)

Infrastructure-as-code version of the five Azure portal labs. Use a **lab tenant only**.

| Lab | SOW item | Terraform | CI verification |
|---|---|---|---|
| 1 | Onboard agents via OAuth 2.0 / OIDC | `infra/lab1_identity.tf` | `verify-token.sh` |
| 2 | Credential issue / rotate / revoke | `infra/lab2_credentials.tf` | `lab2-revoke.yml`, `verify-revoke.sh` |
| 3 | Least privilege, OBO, agent-to-agent, JIT, policy-as-code | `infra/lab3_access.tf`, `policy/` | `verify-agent-to-agent.sh`, `verify-obo.sh` |
| 4 | Discovery, governed vs shadow | `infra/lab4_foundry.tf` | `inventory.sh` (CSV artifact) |
| 5 | Audit events / monitoring | `infra/lab5_monitoring.tf` | `verify-logs.sh` |

HITL: the `lab` GitHub Environment requires a reviewer before any apply or destroy.

## Setup (once)
1. Run `GH_REPO=Deepakdev-lab/agenticidentitydev ./scripts/bootstrap.sh` (`az login` as Global Admin + subscription Owner). It creates the state storage, a deployer app with GitHub OIDC federation (no stored secrets) and its permissions.
2. Add the printed values as GitHub **Actions variables**; create the **Environment `lab`** with required reviewers.
3. Edit `infra/lab.tfvars` (licence flags). Open a PR: `plan` runs fmt, validate, policy tests, plan and a Conftest gate. Merge: `apply-and-verify` runs behind approval.

## Licence flags
Without Entra ID P1/P2 the group-to-app assignment, sign-in log export (Lab 5) and PIM (JIT) are skipped, so the rest still applies. Set `has_entra_p1` / `has_entra_p2` in `infra/lab.tfvars`.

## Things to know
- **Secrets are in Terraform state** (`azuread_application_password`). The state account is private and RBAC-only; keep it that way. Federated credentials or certificates avoid this and are the production choice.
- **Revocation**: removing a secret or disabling the service principal blocks *new* tokens; already-issued tokens live until expiry. `lab2-revoke.yml` demonstrates both.
- **Agent sign-ins** are in `AADServicePrincipalSignInLogs`, not `SigninLogs`. Secret add/delete events are in `AuditLogs`.
- **JIT**: a human activates PIM; service principals cannot.
- **Foundry agents** are created in a project via portal/SDK; Terraform builds the account, and `inventory.sh` reads its tags. Bedrock: add rows from `aws bedrock-agent list-agents`.
- **OBO test** uses password sign-in for a throwaway test user (secrets `LAB_TEST_USER`, `LAB_TEST_PASSWORD`); it is skipped otherwise. Do it interactively otherwise.
- Policy tests: `conftest verify -p policy`. Graph permission IDs in `policy/agent.rego` and `scripts/bootstrap.sh` should be verified against Microsoft docs.
- Cost: Foundry model deployment is off by default (`deploy_model`). Run the `destroy` workflow when finished.
