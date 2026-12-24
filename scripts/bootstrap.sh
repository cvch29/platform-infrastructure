#!/usr/bin/env bash
set -euo pipefail
ENVIRONMENT="" SUB="" ORG="" SA="" SA_SUB="" LOCATION=eastus2 REPO=platform-infrastructure REPO_SUBJECT="" APPLY=false
while (( $# )); do
  case "$1" in
    --env) ENVIRONMENT=$2; shift 2 ;;
    --subscription) SUB=$2; shift 2 ;;
    --org) ORG=$2; shift 2 ;;
    --state-account) SA=$2; shift 2 ;;
    --state-subscription) SA_SUB=$2; shift 2 ;;
    --location) LOCATION=$2; shift 2 ;;
    --repo) REPO=$2; shift 2 ;;
    --repo-subject) REPO_SUBJECT=$2; shift 2 ;;
    --apply) APPLY=true; shift ;;
    *) echo "Opción desconocida: $1" >&2; exit 2 ;;
  esac
done
[[ "$ENVIRONMENT" =~ ^(shared|dev|qa|prod|tools)$ ]] || { echo "--env shared|dev|qa|prod|tools" >&2; exit 2; }
[[ -n "$SUB" && -n "$ORG" && -n "$SA" && -n "$SA_SUB" ]] || { echo "Faltan --subscription, --org, --state-account o --state-subscription" >&2; exit 2; }

REPO_SUBJECT="${REPO_SUBJECT:-repo:$ORG/$REPO}"
[[ "$REPO_SUBJECT" =~ ^repo:[A-Za-z0-9-]+(@[0-9]+)?/[A-Za-z0-9._-]+(@[0-9]+)?$ ]] || { echo "--repo-subject debe ser repo:<org>[@id]/<repo>[@id]" >&2; exit 2; }

run() { if $APPLY; then "$@"; else printf '%q ' "$@"; echo; fi; }
get() { local ph=$1; shift; if $APPLY; then "$@"; else echo "<$ph>"; fi; }
assign() { run az role assignment create --assignee-object-id "$1" --assignee-principal-type ServicePrincipal --role "$2" --scope "$3" "${@:4}" --only-show-errors -o none; }

RG="rg-infra-$ENVIRONMENT"
SCOPE="/subscriptions/$SUB"
run az group create --subscription "$SUB" -n "$RG" -l "$LOCATION" -o none
for p in Microsoft.Compute Microsoft.Network Microsoft.ContainerService Microsoft.ContainerRegistry Microsoft.KeyVault Microsoft.ApiManagement Microsoft.Web \
  Microsoft.Storage Microsoft.DBforPostgreSQL Microsoft.ServiceBus Microsoft.OperationalInsights Microsoft.Insights Microsoft.ManagedIdentity \
  Microsoft.Consumption Microsoft.OperationsManagement; do
  run az provider register --subscription "$SUB" -n "$p" -o none
done

run az storage container create --subscription "$SA_SUB" --account-name "$SA" -n "infra-$ENVIRONMENT" --auth-mode login -o none
[[ "$ENVIRONMENT" == shared ]] || run az storage container create --subscription "$SA_SUB" --account-name "$SA" -n infra-shared --auth-mode login -o none
SA_ID=$(get storage-account-id az storage account show --subscription "$SA_SUB" -n "$SA" --query id -o tsv)
container() { echo "$SA_ID/blobServices/default/containers/infra-$1"; }

STACKS_DIR="$(cd "$(dirname "$0")/.." && pwd)/environments/$ENVIRONMENT"
for dir in "$STACKS_DIR"/*/; do
  stack=$(basename "$dir")
  [[ -f "$dir/terragrunt.hcl" ]] || continue
  exists=$(get "false" az storage blob exists --subscription "$SA_SUB" --account-name "$SA" -c "infra-$ENVIRONMENT" -n "$stack.tfstate" --auth-mode login --query exists -o tsv)
  [[ "$exists" == true ]] && continue
  empty=$(mktemp)
  printf '{"version":4,"terraform_version":"1.9.0","serial":0,"lineage":"%s","outputs":{},"resources":[],"check_results":null}\n' "$(uuidgen | tr 'A-Z' 'a-z')" > "$empty"
  run az storage blob upload --subscription "$SA_SUB" --account-name "$SA" -c "infra-$ENVIRONMENT" -n "$stack.tfstate" -f "$empty" --auth-mode login --only-show-errors -o none
done

for kind in plan apply; do
  ID="id-infra-$kind-$ENVIRONMENT"
  GH_ENV="infra-$ENVIRONMENT"; [[ "$kind" == apply ]] || GH_ENV+="-plan"
  run az identity create --subscription "$SUB" -g "$RG" -n "$ID" -l "$LOCATION" -o none
  run az identity federated-credential create --subscription "$SUB" -g "$RG" --identity-name "$ID" -n "gh-$REPO" \
    --issuer https://token.actions.githubusercontent.com --subject "$REPO_SUBJECT:environment:$GH_ENV" \
    --audiences api://AzureADTokenExchange -o none
  OID=$(get "principal-id de $ID" az identity show --subscription "$SUB" -g "$RG" -n "$ID" --query principalId -o tsv)
  CID=$(get "client-id de $ID" az identity show --subscription "$SUB" -g "$RG" -n "$ID" --query clientId -o tsv)
  if [[ "$kind" == plan ]]; then
    assign "$OID" Reader "$SCOPE"
    assign "$OID" "Azure Kubernetes Service Cluster User Role" "$SCOPE"
    assign "$OID" "Storage Blob Data Reader" "$(container "$ENVIRONMENT")"
  else
    assign "$OID" Contributor "$SCOPE"
    P='{8e3af657-a8ff-443c-a75c-2fe8c4bcb635, 18d7d88d-d35e-4fb5-a5c3-7773c20a72d9, f58310d9-a9f6-439a-9e8d-f62e7b41a168}'
    R='Microsoft.Authorization/roleAssignments'
    assign "$OID" "Role Based Access Control Administrator" "$SCOPE" --condition-version 2.0 --condition \
      "((!(ActionMatches{'$R/write'})) OR (@Request[$R:RoleDefinitionId] ForAnyOfAllValues:GuidNotEquals $P)) AND ((!(ActionMatches{'$R/delete'})) OR (@Resource[$R:RoleDefinitionId] ForAnyOfAllValues:GuidNotEquals $P))"
    assign "$OID" "Storage Blob Data Contributor" "$(container "$ENVIRONMENT")"
  fi
  [[ "$ENVIRONMENT" == shared ]] || assign "$OID" "Storage Blob Data Reader" "$(container shared)"
  echo "# GitHub · $REPO · environment $GH_ENV → secrets AZURE_CLIENT_ID=$CID · AZURE_SUBSCRIPTION_ID=$SUB"
done
