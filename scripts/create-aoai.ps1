param(
  [string]$Subscription   = "<your-subscription-id-or-name>",
  [string]$ResourceGroup  = "rg-aoai-demo",
  [string]$Location       = "swedencentral",
  [string]$PreferredModelsCsv = "gpt-4o,gpt-4.1,gpt-35-turbo",
  [string]$DeploymentName = "chat-demo"
)

function Require-AzCli {
  if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    throw "Azure CLI (az) not found. Install with: winget install Microsoft.AzureCLI"
  }
}

function Ensure-LoggedIn {
  try { az account show 1>$null 2>$null } catch {
    Write-Host "🔐 Running 'az login'..." -ForegroundColor Yellow
    az login | Out-Null
  }
}

function Pick-SupportedModel {
  param([string]$Rg, [string]$Account, [string[]]$Preferred)
  $models = az cognitiveservices account list-models -g $Rg -n $Account | ConvertFrom-Json
  if (-not $models) { throw "No models returned by list-models. Check region/subscription permissions." }
  foreach ($p in $Preferred) {
    $candidate = $models | Where-Object { $_.name -eq $p } | Sort-Object -Property version -Descending | Select-Object -First 1
    if ($candidate) { return $candidate }
  }
  $any = $models | Where-Object { $_.name -like "gpt-*" } | Sort-Object -Property version -Descending | Select-Object -First 1
  if ($any) { return $any }
  throw "Could not find any supported GPT models for this resource."
}

Require-AzCli
Ensure-LoggedIn
az account set --subscription $Subscription
az provider register --namespace Microsoft.CognitiveServices | Out-Null
az group create -n $ResourceGroup -l $Location | Out-Null

$AOAI_NAME = "aoai$((Get-Random -Maximum 99999))"
Write-Host "Creating Azure OpenAI account '$AOAI_NAME' in $Location..."
az cognitiveservices account create -g $ResourceGroup -n $AOAI_NAME -l $Location --kind OpenAI --sku S0 --yes | Out-Null

Write-Host "Discovering supported models..."
$preferred = $PreferredModelsCsv.Split(",") | ForEach-Object { $_.Trim() }
$model = Pick-SupportedModel -Rg $ResourceGroup -Account $AOAI_NAME -Preferred $preferred
$mn = $model.name; $mv = $model.version
Write-Host "Deploying model: $mn (version $mv) as '$DeploymentName'"

# ✅ Updated: use --sku and --capacity
az cognitiveservices account deployment create `
  -g $ResourceGroup -n $AOAI_NAME `
  --deployment-name $DeploymentName `
  --model-name $mn `
  --model-version $mv `
  --model-format OpenAI `
  --sku Standard `
  --capacity 1 | Out-Null

$ENDPOINT = (az cognitiveservices account show -g $ResourceGroup -n $AOAI_NAME --query properties.endpoint -o tsv)
$KEY      = (az cognitiveservices account keys list -g $ResourceGroup -n $AOAI_NAME --query key1 -o tsv)

$envPath = Join-Path (Split-Path $PSScriptRoot -Parent) ".env"
Set-Content -Path $envPath -Value @"
OpenAI__Endpoint=$ENDPOINT
OpenAI__ApiKey=$KEY
OpenAI__Deployment=$DeploymentName
"@

Write-Host ""
Write-Host "✅ Azure OpenAI ready"
Write-Host "Endpoint:  $ENDPOINT"
Write-Host "Key:       $KEY"
Write-Host "Deployment:$DeploymentName"
Write-Host "Saved to .env → $envPath"
