#!/usr/bin/env bash
set -euo pipefail

SUBSCRIPTION="${1:-<your-subscription-id-or-name>}"
RG="rg-aoai-demo"
LOCATION="swedencentral"
AOAI_NAME="aoai$RANDOM"
DEPLOY_NAME="chat-demo"
# Preference order; script will pick the first available
PREFERRED=("gpt-4o" "gpt-4.1" "gpt-35-turbo")

az account set --subscription "$SUBSCRIPTION"
az provider register --namespace Microsoft.CognitiveServices >/dev/null
az group create -n "$RG" -l "$LOCATION" >/dev/null

echo "Creating Azure OpenAI account $AOAI_NAME in $LOCATION..."
az cognitiveservices account create \
  -g "$RG" -n "$AOAI_NAME" \
  -l "$LOCATION" --kind OpenAI \
  --sku S0 --yes >/dev/null

# List models and pick a supported one
models_json=$(az cognitiveservices account list-models -g "$RG" -n "$AOAI_NAME")
if [ -z "$models_json" ] || [ "$models_json" = "[]" ]; then
  echo "No models returned. Check region/subscription access."; exit 1
fi

pick_model() {
  name="$1"
  echo "$models_json" | jq -r "[.[] | select(.name==\"$name\")] | sort_by(.version) | last | .name + \" \" + .version" 2>/dev/null
}

SELECTED_NAME=""; SELECTED_VER=""
for m in "${PREFERRED[@]}"; do
  line=$(pick_model "$m")
  if [ -n "$line" ] && [ "$line" != "null null" ]; then
    SELECTED_NAME=$(echo "$line" | awk '{print $1}')
    SELECTED_VER=$(echo "$line" | awk '{print $2}')
    break
  fi
done

if [ -z "$SELECTED_NAME" ]; then
  line=$(echo "$models_json" | jq -r '[.[] | select(.name|startswith("gpt-"))] | sort_by(.version) | last | .name + " " + .version')
  [ -z "$line" ] && { echo "Could not find a supported GPT model."; exit 1; }
  SELECTED_NAME=$(echo "$line" | awk '{print $1}')
  SELECTED_VER=$(echo "$line" | awk '{print $2}')
fi

echo "Deploying $SELECTED_NAME ($SELECTED_VER) as $DEPLOY_NAME..."
az cognitiveservices account deployment create \
  -g "$RG" -n "$AOAI_NAME" \
  --deployment-name "$DEPLOY_NAME" \
  --model-name "$SELECTED_NAME" \
  --model-version "$SELECTED_VER" \
  --model-format OpenAI \
  --sku Standard \
  --capacity 1 >/dev/null

ENDPOINT=$(az cognitiveservices account show -g "$RG" -n "$AOAI_NAME" --query properties.endpoint -o tsv)
KEY=$(az cognitiveservices account keys list -g "$RG" -n "$AOAI_NAME" --query key1 -o tsv)

cat > "$(dirname "$0")/../.env" <<EOF
OpenAI__Endpoint=$ENDPOINT
OpenAI__ApiKey=$KEY
OpenAI__Deployment=$DEPLOY_NAME
EOF

echo "✅ Azure OpenAI ready"
echo "Endpoint:  $ENDPOINT"
echo "Key:       $KEY"
echo "Deployment:$DEPLOY_NAME"
echo "Saved to .env at project root."
