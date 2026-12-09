// Azure resources for the demo. `azd up` deploys this file.

@description('Location of the resources.')
param location string = resourceGroup().location

var suffix = uniqueString(resourceGroup().id)

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${suffix}'
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-${suffix}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: workspace.id
  }
}

// Local authentication stays enabled, because this file creates the feature flag by using access keys.
// The app and the pipeline use Microsoft Entra ID.
resource appConfiguration 'Microsoft.AppConfiguration/configurationStores@2024-06-01' = {
  name: 'appcs-${suffix}'
  location: location
  sku: {
    name: 'free'
  }
}

// Lets you run the app and change the demo settings.
resource appConfigurationDataOwner 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(appConfiguration.id, deployer().objectId, 'App Configuration Data Owner')
  scope: appConfiguration
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b')
    principalId: deployer().objectId
  }
}

// The feature flag that the pipeline rolls out. It starts at 0%.
resource betaFeatureFlag 'Microsoft.AppConfiguration/configurationStores/keyValues@2024-06-01' = {
  parent: appConfiguration
  name: '.appconfig.featureflag~2FBeta'
  properties: {
    contentType: 'application/vnd.microsoft.appconfig.ff+json;charset=utf-8'
    value: string({
      id: 'Beta'
      enabled: true
      conditions: {
        client_filters: [
          {
            name: 'Microsoft.Targeting'
            parameters: {
              Audience: {
                Users: []
                Groups: []
                DefaultRolloutPercentage: 0
              }
            }
          }
        ]
      }
      telemetry: {
        enabled: true
      }
    })
  }
}

// The guardrail alert rule from the tutorial.
module guardrail 'guardrail.bicep' = {
  name: 'guardrail'
  params: {
    appInsightsName: appInsights.name
    location: location
  }
}

output AZURE_APPCONFIGURATION_ENDPOINT string = appConfiguration.properties.endpoint
output APPLICATIONINSIGHTS_CONNECTION_STRING string = appInsights.properties.ConnectionString
