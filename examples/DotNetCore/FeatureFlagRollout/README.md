# Azure App Configuration - Feature flag rollout with automatic rollback

This example rolls out a feature flag in steps with Azure Pipelines, and rolls it back automatically when an Azure Monitor alert fires. It's a runnable version of the tutorials [Roll out a feature flag in stages](https://learn.microsoft.com/azure/azure-app-configuration/howto-staged-rollout-azure-pipelines) and [Roll back a feature flag automatically](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines).

![A pipeline run that rolled back the feature flag at 10%](media/rolled-back.png)

## Files

| File | What it does |
| --- | --- |
| *azure.yaml* | Tells the Azure Developer CLI (`azd`) that this folder is a project, and prints the values that you need after `azd up`. |
| *infra/main.bicep* | The Azure resources that `azd up` creates: an App Configuration store with the **Beta** feature flag, an Application Insights resource, and the guardrail alert. |
| *infra/guardrail.bicep*, *infra/guardrail.kql* | The guardrail alert and its query. The alert fires when requests that get Beta fail more often than requests that don't. |
| *pipelines/beta-rollout.yml* | The pipeline. It rolls out Beta to 10%, 50%, and then 100% of users. |
| *pipelines/templates/rollout-step.yml* | One rollout step. It sets the percentage, and then checks the guardrail alert. If the alert fires, it sets the percentage back to 0%. |
| *pipelines/templates/set-rollout-percentage.yml* | Sets the rollout percentage of Beta with the Azure CLI. |
| *app* | A web app that uses Beta, and sends telemetry to Application Insights. |

The guardrail and pipeline files are the same as in the second tutorial.

## Prerequisites

- An Azure subscription in which you can assign roles, and an Azure DevOps project.
- The [Azure Developer CLI](https://aka.ms/azd-install) and the [.NET 10 SDK](https://dotnet.microsoft.com/download).

## Run the demo

Run all commands in this folder, where *azure.yaml* is.

1. Create the Azure resources in *infra/main.bicep*. When `azd up` finishes, it prints the values that you need in the next steps.

    ```console
    azd up
    ```

    To use your own App Configuration store and Application Insights resource instead, [create the feature flag](https://learn.microsoft.com/azure/azure-app-configuration/howto-staged-rollout-azure-pipelines#create-the-feature-flag), [enable its telemetry](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#enable-telemetry-for-the-feature-flag), and [create the alert](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#create-the-alert) as described in the tutorials.

1. Create the pipeline from the files in the *pipelines* folder. Follow [Give the pipeline access to Azure](https://learn.microsoft.com/azure/azure-app-configuration/howto-staged-rollout-azure-pipelines#give-the-pipeline-access-to-azure) and [Create the pipeline](https://learn.microsoft.com/azure/azure-app-configuration/howto-staged-rollout-azure-pipelines#create-the-pipeline) in the first tutorial, and [Give the pipeline access to alerts](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines#give-the-pipeline-access-to-alerts) in the second tutorial. In *pipelines/beta-rollout.yml*, use `AZURE_APPCONFIGURATION_ENDPOINT` for `appConfigurationEndpoint`, and `AZURE_RESOURCE_GROUP` for `guardrailResourceGroup`.

1. Set `AZURE_APPCONFIGURATION_ENDPOINT` and `APPLICATIONINSIGHTS_CONNECTION_STRING` in *app/appsettings.json* or as environment variables, and then start the app. Keep it running. The app simulates 2,000 users. Every 30 seconds, it prints how many requests got Beta and how many failed.

    ```console
    dotnet run --project app
    ```

1. Run the pipeline. The Beta feature has a bug that fails 20% of its requests, so the alert fires, and the pipeline rolls Beta back to 0% within 15 minutes. After that, no requests get Beta, and requests stop failing.
