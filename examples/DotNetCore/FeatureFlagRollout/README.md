# Azure App Configuration - Feature flag rollout with automatic rollback

This example rolls out a feature flag to more and more users with Azure Pipelines, and rolls it back automatically when an Azure Monitor alert fires. It's a runnable version of the tutorial [Roll out a feature flag with automatic rollback](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines). A setup wizard creates everything that the example needs, and a traffic generator simulates users, so you can watch a rollback and a full rollout in a little over an hour.

![A pipeline run that rolled back the feature flag at 10%](media/rolled-back.png)

## Features

- **Rollout pipeline** (`pipelines`): Rolls out the **Beta** feature flag to 10%, 50%, and then 100% of users. After each step, it checks the guardrail alert. If the alert fires, the pipeline sets Beta back to 0% and stops.
- **Guardrail alert** (`monitoring`): An Azure Monitor alert that fires when requests with Beta fail more often than requests without it.
- **Web app** (`app/WebApp`): An ASP.NET Core app that loads Beta with the App Configuration provider, and sends requests and feature flag evaluation events to Application Insights. A setting in App Configuration turns on a simulated bug in Beta.
- **Traffic generator** (`app/TrafficGenerator`): Sends 10 requests per second from 2,000 simulated users.
- **Setup wizard** (`setup.ps1`): Creates the Azure resources (`infra`) and an Azure DevOps project with the pipeline.

## Prerequisites

- An Azure subscription in which you can create resources and assign roles, for example as an Owner.
- An Azure DevOps organization in which you can create projects. The organization needs a Microsoft-hosted parallel job, which new organizations might not have. See [Configure and pay for parallel jobs](https://learn.microsoft.com/azure/devops/pipelines/licensing/concurrent-jobs).
- [PowerShell 7.4 or later](https://learn.microsoft.com/powershell/scripting/install/installing-powershell), the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli), and the [.NET 10 SDK](https://dotnet.microsoft.com/download).

## Setup

1. Clone this repo, and go to this folder in PowerShell 7 (`pwsh`).

    ```powershell
    git clone https://github.com/Azure/AppConfiguration.git
    cd AppConfiguration/examples/DotNetCore/FeatureFlagRollout
    ```

1. Run the setup wizard. It asks for your Azure subscription and your Azure DevOps organization, and takes about 5 minutes. If Azure DevOps uses a different account than Azure, the wizard asks you to sign in to it.

    ```powershell
    ./setup.ps1
    ```

## Run the demo

1. Start the app and the traffic, and keep them running.

    ```powershell
    ./run-app.ps1
    ```

    Every 30 seconds, you see how many requests got Beta and how many failed:

    ```output
    [10:29:35] Beta: 32 of 300 requests (11%). Errors: 18.8% with Beta, 2.2% without.
    ```

1. Run the **beta-rollout** pipeline. The wizard shows its link. Beta has a bug that fails 20% of its requests, so the guardrail alert fires, and the pipeline sets Beta back to 0%. This takes about 10 minutes.

1. Fix the bug, and wait until the alert is resolved. This takes about 30 minutes.

    ```powershell
    ./set-bug.ps1 off
    ./status.ps1 -Watch
    ```

1. Run the pipeline again. This time, it rolls out Beta to all users in about 35 minutes.

    ![A pipeline run that rolled out the feature flag to all users](media/rolled-out.png)

1. Delete the demo resources.

    ```powershell
    ./cleanup.ps1
    ```

## How it works

```mermaid
flowchart LR
    pipeline[Azure Pipelines] -- Sets the rollout percentage --> flag[Beta feature flag<br>in App Configuration]
    flag -- Refreshes --> app[Web app]
    traffic[Traffic generator] --> app
    app -- Requests and<br>feature flag events --> insights[Application Insights]
    insights --> alert[Guardrail alert]
    pipeline -- Checks after each step --> alert
```

The app reads two settings: `AppConfiguration:Endpoint`, the endpoint of your App Configuration store, and `APPLICATIONINSIGHTS_CONNECTION_STRING`. `run-app.ps1` sets them as environment variables from `.state/settings.json`, which `setup.ps1` creates. The app signs in to App Configuration with your Azure CLI account.

For details, see the [tutorial](https://learn.microsoft.com/azure/azure-app-configuration/howto-guarded-rollout-azure-pipelines).

## Cost

Run `./cleanup.ps1` when you're done, because some resources cost a little.

| Resource | Cost |
| --- | --- |
| App Configuration | Free tier. If you already have three free stores in the region, the wizard uses the Developer tier, which costs about $0.12 a day. |
| Application Insights | The app sends about 60 MB of telemetry an hour. To limit the cost if you forget to stop the app, the Log Analytics workspace stops collecting data after 1 GB a day. See [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/). |
| Alert rule | About $1.50 a month. |
| Azure Pipelines | Each run uses a few minutes of Microsoft-hosted agent time. |

## Troubleshooting

- **The pipeline run waits for an agent, or fails with "No hosted parallelism has been purchased or granted".** Your Azure DevOps organization needs a Microsoft-hosted parallel job. See [Configure and pay for parallel jobs](https://learn.microsoft.com/azure/devops/pipelines/licensing/concurrent-jobs).
- **The second run fails at the first check.** The alert from the first run is still fired. Wait until `./status.ps1` shows that it isn't, and then run the pipeline again.
- **The app shows 429 errors, or the rollout percentage doesn't change in the app.** The Free tier of App Configuration allows 1,000 requests a day, and the app uses about 250 an hour. Stop the app when you don't use it. To use the Developer tier instead, run `./cleanup.ps1`, and then run `./setup.ps1 -AppConfigurationSku developer`.
- **The setup stopped partway.** Run `./setup.ps1` again. It continues where it stopped.
- **Windows doesn't let you run the scripts.** If you downloaded the files in a ZIP file, run `Get-ChildItem -Recurse -Filter *.ps1 | Unblock-File`.
