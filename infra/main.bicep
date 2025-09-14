@description('Region for all resources')
param location string = resourceGroup().location

@description('Prefix for resource names (letters/numbers only, short)')
param namePrefix string

@description('Existing Azure OpenAI resource name (without https)')
param openAiName string

@description('Functions plan SKU (Y1 = Consumption)')
param sku string = 'Y1'

var stgName = toLower('${namePrefix}stg${uniqueString(resourceGroup().id)}')[0..23]

resource stg 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: stgName
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
}

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${namePrefix}-plan'
  location: location
  sku: {
    name: sku
    tier: sku == 'Y1' ? 'Dynamic' : 'ElasticPremium'
  }
}

resource func 'Microsoft.Web/sites@2023-12-01' = {
  name: '${namePrefix}-func'
  location: location
  kind: 'functionapp,linux'
  properties: {
    serverFarmId: plan.id
    siteConfig: {
      linuxFxVersion: 'DOTNET-ISOLATED|8.0'
      appSettings: [
        { name: 'AzureWebJobsStorage', value: stg.listKeys().keys[0].value }
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'dotnet-isolated' }
        { name: 'WEBSITE_RUN_FROM_PACKAGE', value: '1' }
        { name: 'OpenAI__Endpoint', value: 'https://${openAiName}.openai.azure.com/' }
        { name: 'OpenAI__ApiKey', value: '' } // set via Key Vault or pipeline variable
        { name: 'OpenAI__Deployment', value: 'gpt-4o-mini' }
      ]
      alwaysOn: sku != 'Y1'
    }
    httpsOnly: true
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource ai 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: openAiName
}

output functionAppName string = func.name
output functionAppUrl string = 'https://${func.name}.azurewebsites.net'
