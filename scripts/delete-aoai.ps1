[CmdletBinding()]
param(
  [string]$Subscription   = "<your-subscription-id-or-name>",
  [string]$ResourceGroup  = "rg-aoai-demo",
  [string]$AccountName    = "",               # optional: AOAI account name if deleting only the account
  [string]$DeploymentName = "",               # optional: specific deployment to delete
  [switch]$DeleteResourceGroup,               # if set, deletes the entire RG (default if AccountName is empty)
  [switch]$Force                                  # skip confirmation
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

Require-AzCli
Ensure-LoggedIn
if ($Subscription -and $Subscription -ne "<your-subscription-id-or-name>") {
  az account set --subscription $Subscription | Out-Null
}

# Default mode: delete resource group if no account is provided OR -DeleteResourceGroup is set
if ($DeleteResourceGroup -or [string]::IsNullOrWhiteSpace($AccountName)) {
  if (-not $Force) {
    $confirm = Read-Host "This will delete the entire resource group '$ResourceGroup'. Type 'YES' to proceed"
    if ($confirm -ne "YES") { Write-Host "Aborted."; exit 0 }
  }
  Write-Host "🧹 Deleting resource group '$ResourceGroup'..."
  az group delete -n $ResourceGroup --yes --no-wait
  Write-Host "✅ Delete requested. Resources in '$ResourceGroup' will be removed."
  exit 0
}

# Otherwise: selective cleanup within the AOAI account
if ($DeploymentName) {
  Write-Host "🗑️ Deleting deployment '$DeploymentName' from account '$AccountName' in RG '$ResourceGroup'..."
  az cognitiveservices account deployment delete -g $ResourceGroup -n $AccountName --deployment-name $DeploymentName --yes
  Write-Host "✅ Deployment deleted."
}

# If only AccountName provided (no DeploymentName), offer to delete the whole AOAI account
if (-not $DeploymentName) {
  if (-not $Force) {
    $confirmAcc = Read-Host "Delete entire Azure OpenAI account '$AccountName' in RG '$ResourceGroup'? Type 'YES' to confirm"
    if ($confirmAcc -ne "YES") { Write-Host "Skipped account deletion."; exit 0 }
  }
  Write-Host "🗑️ Deleting Azure OpenAI account '$AccountName'..."
  az cognitiveservices account delete -g $ResourceGroup -n $AccountName --yes
  Write-Host "✅ Account deleted."
}
