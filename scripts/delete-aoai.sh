#!/usr/bin/env bash
set -euo pipefail

SUBSCRIPTION="${1:-<your-subscription-id-or-name>}"
RESOURCE_GROUP="${2:-rg-aoai-demo}"
ACCOUNT_NAME="${3:-}"      # optional: AOAI account name if deleting only the account
DEPLOYMENT_NAME="${4:-}"   # optional: specific deployment to delete
FORCE="${FORCE:-false}"    # set FORCE=true to skip prompts
DELETE_RG="${DELETE_RG:-}" # set DELETE_RG=true to force RG deletion

# Helpers
require_az() {
  if ! command -v az >/dev/null 2>&1; then
    echo "Azure CLI (az) not found. Install it first."; exit 1
  fi
}
ensure_login() {
  if ! az account show >/dev/null 2>&1; then
    echo "🔐 Running 'az login'..."
    az login >/dev/null
  fi
}

require_az
ensure_login
if [ "$SUBSCRIPTION" != "<your-subscription-id-or-name>" ]; then
  az account set --subscription "$SUBSCRIPTION" >/dev/null
fi

# Decide default behavior: delete RG if no account specified or DELETE_RG=true
if [ -z "$ACCOUNT_NAME" ] || [ "${DELETE_RG,,}" = "true" ]; then
  if [ "${FORCE,,}" != "true" ]; then
    read -r -p "This will delete the entire resource group '$RESOURCE_GROUP'. Type YES to proceed: " CONFIRM
    [ "$CONFIRM" = "YES" ] || { echo "Aborted."; exit 0; }
  fi
  echo "🧹 Deleting resource group '$RESOURCE_GROUP'..."
  az group delete -n "$RESOURCE_GROUP" --yes --no-wait
  echo "✅ Delete requested. Resources in '$RESOURCE_GROUP' will be removed."
  exit 0
fi

# Selective cleanup
if [ -n "$DEPLOYMENT_NAME" ]; then
  echo "🗑️ Deleting deployment '$DEPLOYMENT_NAME' from account '$ACCOUNT_NAME' in RG '$RESOURCE_GROUP'..."
  az cognitiveservices account deployment delete -g "$RESOURCE_GROUP" -n "$ACCOUNT_NAME" --deployment-name "$DEPLOYMENT_NAME" --yes
  echo "✅ Deployment deleted."
else
  # Delete whole AOAI account (keep RG)
  if [ "${FORCE,,}" != "true" ]; then
    read -r -p "Delete Azure OpenAI account '$ACCOUNT_NAME' in RG '$RESOURCE_GROUP'? Type YES to confirm: " CONFIRM_ACC
    [ "$CONFIRM_ACC" = "YES" ] || { echo "Skipped account deletion."; exit 0; }
  fi
  echo "🗑️ Deleting Azure OpenAI account '$ACCOUNT_NAME'..."
  az cognitiveservices account delete -g "$RESOURCE_GROUP" -n "$ACCOUNT_NAME" --yes
  echo "✅ Account deleted."
fi
