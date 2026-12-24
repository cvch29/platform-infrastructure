#!/usr/bin/env bash
set -euo pipefail
ENVIRONMENT="" SUB="" SA="" SA_SUB="" STATE_RG="" CONFIRM="" LOCATION=eastus2 BOOTSTRAP=false RESET_STATE=false APPLY=false
while (( $# )); do
  case "$1" in
    --env) ENVIRONMENT=$2; shift 2 ;;
    --subscription) SUB=$2; shift 2 ;;
    --state-account) SA=$2; shift 2 ;;
    --state-subscription) SA_SUB=$2; shift 2 ;;
    --state-resource-group) STATE_RG=$2; shift 2 ;;
    --location) LOCATION=$2; shift 2 ;;
    --bootstrap) BOOTSTRAP=true; shift ;;
    --reset-state) RESET_STATE=true; shift ;;
    --confirm) CONFIRM=$2; shift 2 ;;
    --apply) APPLY=true; shift ;;
    *) echo "Opción desconocida: $1" >&2; exit 2 ;;
  esac
done
[[ "$ENVIRONMENT" =~ ^(shared|dev|qa|prod|tools|all)$ ]] || { echo "--env shared|dev|qa|prod|tools|all" >&2; exit 2; }
[[ "$SUB" =~ ^[0-9a-f-]{36}$ ]] || { echo "Falta --subscription <id>" >&2; exit 2; }
if $BOOTSTRAP || $RESET_STATE; then
  [[ -n "$SA" && -n "$SA_SUB" ]] || { echo "--bootstrap y --reset-state requieren --state-account y --state-subscription" >&2; exit 2; }
fi
! { $BOOTSTRAP && $RESET_STATE; } || { echo "--reset-state no aplica con --bootstrap (el contenedor se borra)" >&2; exit 2; }
[[ -z "$STATE_RG" || ( "$ENVIRONMENT" == all && $BOOTSTRAP == true ) ]] || { echo "--state-resource-group solo con --env all --bootstrap" >&2; exit 2; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENVS="$ENVIRONMENT"; [[ "$ENVIRONMENT" == all ]] && ENVS="tools prod qa dev shared"

run() { if $APPLY; then "$@"; else printf '%q ' "$@"; echo; fi; }
exists() { [[ "$(az group exists --subscription "$SUB" -n "$1")" == true ]]; }
drop() { if exists "$1"; then echo "## $1"; run az group delete --subscription "$SUB" -n "$1" --yes; else echo "## $1 no existe"; fi; }

if [[ "$ENVIRONMENT" == shared ]]; then
  for env in dev qa prod tools; do
    for rg in "rg-platform-$env" "rg-aks-$env"; do
      ! exists "$rg" || { echo "shared se borra al final: todavía existe $rg" >&2; exit 1; }
    done
  done
fi

if $APPLY; then
  NAME=$(az account show --subscription "$SUB" --query name -o tsv)
  ANSWER="$CONFIRM"
  if [[ -z "$ANSWER" ]]; then
    printf 'Se borra %s en la suscripción "%s" (%s). Escribe el nombre del ambiente (%s) para confirmar: ' "$ENVS" "$NAME" "$SUB" "$ENVIRONMENT"
    read -r ANSWER
  fi
  [[ "$ANSWER" == "$ENVIRONMENT" ]] || { echo "Cancelado: la confirmación no coincide con $ENVIRONMENT" >&2; exit 1; }
fi

APIMS=""
for env in $ENVS; do
  echo "# ===== $env"
  if [[ -f "$ROOT/environments/$env/apim/terragrunt.hcl" ]]; then
    ORG=$(sed -n 's/^ *organization *= *"\(.*\)"/\1/p' "$ROOT/environments/$env/env.hcl")
    APIM="apim-$ORG-$env"
    if exists rg-apim && az apim show --subscription "$SUB" -g rg-apim -n "$APIM" -o none 2>/dev/null; then
      echo "## APIM $APIM"
      run az apim delete --subscription "$SUB" -g rg-apim -n "$APIM" --yes
    fi
    APIMS="$APIMS $APIM"
  fi
  for rg in "rg-aks-$env" "rg-func-$env" "rg-data-$env" "rg-workload-identities-$env" "rg-identities-$env" "rg-platform-$env" "rg-registry-$env"; do
    drop "$rg"
  done
  if $BOOTSTRAP; then
    for kind in plan apply; do
      OID=$(az identity show --subscription "$SUB" -g "rg-infra-$env" -n "id-infra-$kind-$env" --query principalId -o tsv 2>/dev/null || true)
      [[ -n "$OID" ]] || continue
      IDS=$(az role assignment list --subscription "$SUB" --assignee "$OID" --all --query "[].id" -o tsv)
      [[ -z "$IDS" ]] || { echo "## roles de id-infra-$kind-$env"; run az role assignment delete --subscription "$SUB" --ids $IDS; }
    done
    drop "rg-infra-$env"
    [[ -n "$STATE_RG" ]] || run az storage container delete --subscription "$SA_SUB" --account-name "$SA" -n "infra-$env" --auth-mode login -o none
  fi
  if $RESET_STATE; then
    for dir in "$ROOT/environments/$env"/*/; do
      [[ -f "$dir/terragrunt.hcl" ]] || continue
      stack=$(basename "$dir")
      empty=$(mktemp)
      printf '{"version":4,"terraform_version":"1.9.0","serial":0,"lineage":"%s","outputs":{},"resources":[],"check_results":null}\n' "$(python3 -c 'import uuid; print(uuid.uuid4())')" > "$empty"
      echo "## state vacío infra-$env/$stack.tfstate"
      run az storage blob upload --subscription "$SA_SUB" --account-name "$SA" -c "infra-$env" -n "$stack.tfstate" -f "$empty" --overwrite --auth-mode login --only-show-errors -o none
    done
  fi
done

if exists rg-apim && [[ -z "$(az resource list --subscription "$SUB" -g rg-apim --query '[].id' -o tsv)" ]]; then
  drop rg-apim
fi
for APIM in $APIMS; do
  if az apim deletedservice show --subscription "$SUB" --service-name "$APIM" --location "$LOCATION" -o none 2>/dev/null; then
    echo "## purga de APIM $APIM"
    run az apim deletedservice purge --subscription "$SUB" --service-name "$APIM" --location "$LOCATION"
  fi
done

if [[ "$ENVIRONMENT" == all ]]; then
  drop NetworkWatcherRG
  for rg in $(az group list --subscription "$SUB" --query "[?starts_with(name,'DefaultResourceGroup-')].name" -o tsv); do drop "$rg"; done
  [[ -z "$STATE_RG" ]] || drop "$STATE_RG"
fi

echo "# Key Vault con purge protection: quedan en soft-delete 90 días sin costo y sus nombres siguen reservados"
az keyvault list-deleted --subscription "$SUB" --query "[].{name:name, purge:properties.scheduledPurgeDate}" -o table
