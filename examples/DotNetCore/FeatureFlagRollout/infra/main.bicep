// Azure resources for the demo. setup.ps1 deploys this file.

@description('Location of the resources.')
param location string = resourceGroup().location

@description('Suffix that makes the resource names unique.')
param suffix string

@description('Pricing tier of the App Configuration store.')
@allowed([
  'free'
  'developer'
])
param appConfigurationSku string = 'free'

@description('Object ID of the user or service principal that runs the demo app and scripts.')
param developerPrincipalId string

@description('Type of the principal that runs the demo app and scripts.')
@allowed([
  'User'
  'ServicePrincipal'
])
param developerPrincipalType string = 'User'

var appConfigurationDataOwner = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b')
var monitoringReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '43d0d8ad-25c7-4714-9337-8ba259a9fe05')

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-rollout-demo-${suffix}'
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
    // The app sends about 60 MB of telemetry an hour. The cap limits the cost if you forget to stop it.
    workspaceCapping: {
      dailyQuotaGb: 1
    }
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-rollout-demo-${suffix}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: workspace.id
  }
}

resource store 'Microsoft.AppConfiguration/configurationStores@2024-06-01' = {
  name: 'appcs-rollout-demo-${suffix}'
  location: location
  sku: {
    name: appConfigurationSku
  }
  properties: {
    disableLocalAuth: true
  }
}

// The guardrail alert rule from the tutorial.
module guardrail '../monitoring/guardrail.bicep' = {
  name: 'guardrail'
  params: {
    appInsightsName: appInsights.name
    location: location
  }
}

// The identity that the Azure DevOps service connection uses.
resource pipelineIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-rollout-demo-pipeline-${suffix}'
  location: location
}

// Lets the pipeline change the feature flag.
resource pipelineStoreAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(store.id, pipelineIdentity.id, appConfigurationDataOwner)
  scope: store
  properties: {
    roleDefinitionId: appConfigurationDataOwner
    principalId: pipelineIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// Lets the pipeline read alerts.
resource pipelineAlertAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, pipelineIdentity.id, monitoringReader)
  properties: {
    roleDefinitionId: monitoringReader
    principalId: pipelineIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// Lets you run the app and the demo scripts.
resource developerStoreAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(store.id, developerPrincipalId, appConfigurationDataOwner)
  scope: store
  properties: {
    roleDefinitionId: appConfigurationDataOwner
    principalId: developerPrincipalId
    principalType: developerPrincipalType
  }
}

output appConfigurationName string = store.name
output appConfigurationEndpoint string = store.properties.endpoint
output appInsightsConnectionString string = appInsights.properties.ConnectionString
output alertRuleId string = resourceId('Microsoft.Insights/scheduledQueryRules', 'beta-rollout-guardrail')
output pipelineIdentityName string = pipelineIdentity.name
output pipelineIdentityClientId string = pipelineIdentity.properties.clientId
