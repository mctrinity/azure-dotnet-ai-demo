# Azure .NET AI Demo

This project demonstrates how to build an **Azure Functions (.NET isolated)** app that integrates with **Azure OpenAI**. It also includes IaC, CI/CD, and test examples for freelancing/contracting demo purposes.

---

## Quick Start

### 🔧 Install Azure Functions Core Tools

The `func` CLI is required to run the Functions app locally. Install **Core Tools v4**:

**Windows (winget)**

```powershell
winget install Microsoft.AzureFunctionsCoreTools
```

**Windows (npm)**

```powershell
npm install -g azure-functions-core-tools@4 --unsafe-perm true
```

**Windows (choco)**

```powershell
choco install azure-functions-core-tools-4 -y
```

**macOS/Linux (npm)**

```bash
npm install -g azure-functions-core-tools@4 --unsafe-perm true
```

Confirm install:

```powershell
func --version
```

---

### 1. Clone & Build

```powershell
git clone <repo-url>
cd azure-dotnet-ai-demo
dotnet restore
dotnet build
```

### 2. Local Run

```powershell
cd src/AiDemo.Functions
# For local web UI on :5500, enable CORS so the browser can call the API:
func start --cors http://localhost:5500 --cors http://127.0.0.1:5500
# Or, if you're only testing with curl/Postman:
# func start
```

Endpoint will be available at:

```
http://localhost:7071/api/chat
```

### 3. Call the API

```powershell
curl -X POST http://localhost:7071/api/chat `
  -H "Content-Type: application/json" `
  -d '{ "prompt": "Hello from local!" }'
```

---

## 🔑 Configuration

We support `.env` for local secrets (loaded via [DotNetEnv](https://github.com/tonerdo/dotnet-env)).

Create a `.env` file in the project root:

```ini
OpenAI__Endpoint=https://YOUR-RESOURCE-NAME.openai.azure.com/
OpenAI__ApiKey=YOUR-KEY-HERE
OpenAI__Deployment=gpt-4o
```

Or generate it automatically (see below).

---

## 🚀 Provision Azure OpenAI with Scripts

The repo ships helper scripts in `scripts/` to spin up Azure OpenAI resources and auto-generate `.env`.

### Windows (PowerShell)

```powershell
./scripts/create-aoai.ps1 -Subscription "<sub-id>"
```

### Linux/macOS/WSL (Bash)

```bash
bash scripts/create-aoai.sh "<sub-id>"
```

This will:

* Create a resource group `rg-aoai-demo`
* Deploy a supported chat model (auto-picked)
* Save keys + endpoint into `.env`

Then just:

```powershell
func start
```

### Script Sources

#### `scripts/create-aoai.ps1`

```powershell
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

# Updated to new API: use --sku and --capacity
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
```

#### `scripts/create-aoai.sh`

```bash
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
  # fallback: any gpt-* model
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
```

---

## 🖥️ Web UI (Local)

You can test the chat API via a simple browser UI in the repo root at `web-ui/`. Two options are provided:

### Option A — Minimal static page (fastest)

1. Create the folder and file:

```
web-ui/index.html
```

2. Put this into `web-ui/index.html`:

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Azure Functions Chat Demo</title>
  <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-50 text-gray-900">
  <main class="max-w-3xl mx-auto p-6 space-y-4">
    <h1 class="text-2xl font-semibold">Azure Functions Chat Demo</h1>
    <div class="flex gap-2">
      <input id="prompt" class="flex-1 border rounded px-3 py-2" placeholder="Type a prompt…" />
      <button id="send" class="px-4 py-2 rounded bg-blue-600 text-white">Send</button>
    </div>
    <pre id="out" class="whitespace-pre-wrap bg-white border rounded p-3 min-h-[120px]"></pre>
  </main>

  <script>
    const $ = (id) => document.getElementById(id);
    document.getElementById('send').addEventListener('click', async () => {
      const prompt = $('prompt').value.trim();
      $('out').textContent = 'Loading…';
      try {
        const res = await fetch('http://localhost:7071/api/chat', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ prompt })
        });
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        const data = await res.json();
        $('out').textContent = data.Output ?? JSON.stringify(data, null, 2);
      } catch (e) {
        $('out').textContent = 'Error: ' + (e.message || e);
      }
    });
  </script>
</body>
</html>
```

3. Serve the page (any static server is fine):

```powershell
cd web-ui
npx serve -p 5500
```

4. Start **Functions with CORS** allowed for the UI origin:

```powershell
cd src/AiDemo.Functions
func start --cors http://localhost:5500 --cors http://127.0.0.1:5500
```

5. Open `http://localhost:5500` and send a prompt.

> Tip: If you added a strict CSP meta tag, allow the backend in `connect-src` for local dev, e.g. `connect-src 'self' http://localhost:7071`.

---

### Option B — Vite + React (proxy avoids CORS)

1. Create the app:

```powershell
cd <repo-root>
npm create vite@latest web-ui -- --template react-ts
cd web-ui
npm install
```

2. Add a dev proxy to avoid CORS. Create/replace `vite.config.ts`:

```ts
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      '/api': { target: 'http://localhost:7071', changeOrigin: true },
    },
  },
})
```

3. Replace `src/App.tsx`:

```tsx
import { useState } from 'react'

export default function App() {
  const [prompt, setPrompt] = useState('')
  const [response, setResponse] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function send() {
    setLoading(true); setError(null); setResponse(null)
    try {
      const res = await fetch('/api/chat', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ prompt }),
      })
      if (!res.ok) throw new Error(`HTTP ${res.status}`)
      const data = await res.json()
      setResponse(data.Output ?? JSON.stringify(data, null, 2))
    } catch (e: any) {
      setError(e.message || 'Request failed')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div style={{ maxWidth: 720, margin: '2rem auto', fontFamily: 'system-ui' }}>
      <h1>Azure Functions Chat Demo</h1>
      <div style={{ display: 'flex', gap: 8 }}>
        <input
          style={{ flex: 1, padding: 8 }}
          placeholder="Type a prompt…"
          value={prompt}
          onChange={(e) => setPrompt(e.target.value)}
        />
        <button onClick={send} disabled={loading || !prompt.trim()}>
          {loading ? 'Sending…' : 'Send'}
        </button>
      </div>
      {error && <p style={{ color: 'crimson' }}>Error: {error}</p>}
      {response && (
        <pre style={{ background: '#f6f6f6', padding: 12, whiteSpace: 'pre-wrap' }}>
          {response}
        </pre>
      )}
    </div>
  )
}
```

4. Run both:

```powershell
# Terminal 1 — backend
cd src/AiDemo.Functions
func start   # (no --cors needed thanks to Vite proxy)

# Terminal 2 — UI
cd web-ui
npm run dev
```

5. Open the printed Vite URL (usually `http://localhost:5173`) and test the chat.

---

### 🔍 Test Matrix

* **API (curl)**

  ```powershell
  curl -X POST http://localhost:7071/api/chat `
    -H "Content-Type: application/json" `
    -d '{ "prompt": "Hello from local!" }'
  ```
* **UI Option A**

  * Browse to `http://localhost:5500` (served static page)
  * Ensure Functions started with `--cors http://localhost:5500`
* **UI Option B**

  * Browse to Vite dev server (e.g., `http://localhost:5173`)
  * No CORS flags needed

---

### 🧰 Troubleshooting UI

* **CORS errors** (browser says *blocked by CORS*):

  * Option A: Start Functions with `--cors http://localhost:5500` (and `http://127.0.0.1:5500` if needed).
  * Option B (Vite): proxy handles CORS; ensure the `server.proxy['/api']` entry exists.
* **Strict CSP blocks fetch/style**:

  * For local dev, avoid strict CSP or allow `connect-src http://localhost:7071` and any CDN you use.
* **404 on `/api/chat`**:

  * Ensure Functions console shows `Chat: [POST] http://localhost:7071/api/chat` on startup.
* **401/503 to `/backend-api/...`**:

  * From other tabs/extensions/sandboxes; unrelated to this project.

---

## 🧹 Cleanup Azure OpenAI

To delete the provisioned resources and avoid costs, run the cleanup script:

**PowerShell (Windows)**

```powershell
./scripts/delete-aoai.ps1 -ResourceGroup "rg-aoai-demo"
```

**Bash (Linux/macOS/WSL)**

```bash
bash scripts/delete-aoai.sh rg-aoai-demo
```

This will request deletion of the entire resource group and all contained resources.

---

## 🛠️ Infra Quick Usage

* Deploy core infra:

```bash
az deployment group create \
  --resource-group rg-ai-demo \
  --template-file infra/main.bicep
```

* Deploy Function App:

```bash
az functionapp deployment source config-zip \
  -g rg-ai-demo -n func-ai-demo \
  --src ./publish.zip
```

* Test deployed API:

```bash
curl -X POST https://<your-func>.azurewebsites.net/api/chat \
  -H "Content-Type: application/json" \
  -d '{"prompt":"Hello from cloud!"}'
```

* Cleanup:

```bash
az group delete -n rg-ai-demo --yes --no-wait
```

---

## ✅ Features

* .NET 8 isolated Azure Function
* Simple Chat API using Azure OpenAI
* IaC (Bicep), CI/CD (GitHub Actions), APIM with OpenAPI spec
* Local dev with `.env`
* Easy provision and cleanup scripts for Azure OpenAI
* **Web UI** for local testing (static or React/Vite)

---

## 📂 Project Structure

```
/infra              # Bicep templates
/apim               # OpenAPI definition
/src
  └─ AiDemo.Functions # Function app
/tests              # xUnit tests
/scripts            # helper scripts to provision & cleanup AOAI
/web-ui             # local browser UI (Option A: static index.html; Option B: Vite React app)
```
