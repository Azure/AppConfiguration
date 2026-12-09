@description('Name of the Application Insights resource that your app sends telemetry to.')
param appInsightsName string

@description('Location of the alert rule.')
param location string = resourceGroup().location

resource appInsights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: appInsightsName
}

resource guardrail 'Microsoft.Insights/scheduledQueryRules@2023-12-01' = {
  name: 'beta-rollout-guardrail'
  location: location
  kind: 'LogAlert'
  properties: {
    displayName: 'Beta rollout guardrail'
    description: 'Fires when requests for which the Beta feature flag is enabled fail more often than requests for which it is disabled.'
    severity: 1
    enabled: true
    scopes: [
      appInsights.id
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      allOf: [
        {
          query: loadTextContent('guardrail.kql')
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    autoMitigate: true
  }
}
