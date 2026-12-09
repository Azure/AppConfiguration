# Azure App Configuration - Feature flag rollout with automatic rollback

This example rolls out a feature flag in steps with Azure Pipelines, and rolls it back automatically when an Azure Monitor alert fires. It's a runnable version of the tutorial [Roll out a feature flag with automatic rollback](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines).

![A pipeline run that rolled back the feature flag at 10%](media/rolled-back.png)

## Prerequisites

- An Azure subscription in which you can assign roles, and an Azure DevOps project.
- The [Azure Developer CLI](https://aka.ms/azd-install) and the [.NET 10 SDK](https://dotnet.microsoft.com/download).

## Run the demo

1. Create an App Configuration store with the **Beta** feature flag, an Application Insights resource, and the guardrail alert. When it finishes, `azd` prints the values that you need in the next steps.

    ```console
    azd up
    ```

    To use your own App Configuration store and Application Insights resource instead, [create the feature flag](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#create-the-feature-flag) and [the alert](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#create-the-alert) as described in the tutorial.

1. Create the pipeline from the *pipelines* folder. Follow [Give the pipeline access to Azure](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#give-the-pipeline-access-to-azure) and [Create the pipeline](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#create-the-pipeline) in the tutorial. In *pipelines/beta-rollout.yml*, use `AZURE_APPCONFIGURATION_ENDPOINT` for `appConfigurationEndpoint`, and `AZURE_RESOURCE_GROUP` for `guardrailResourceGroup`.

1. Set `AZURE_APPCONFIGURATION_ENDPOINT` and `APPLICATIONINSIGHTS_CONNECTION_STRING` in *app/appsettings.json* or as environment variables, and then start the app. Keep it running. The app simulates 2,000 users. Every 30 seconds, it prints how many requests got Beta and how many failed.

    ```console
    dotnet run --project app
    ```

1. Run the pipeline. The Beta feature has a bug that fails 20% of its requests, so the alert fires, and the pipeline rolls Beta back to 0% within 15 minutes. After that, no requests get Beta, and requests stop failing.
