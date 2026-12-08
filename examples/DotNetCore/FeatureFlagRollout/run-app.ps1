#Requires -Version 7.4
<#
.SYNOPSIS
    Starts the demo web app and sends it traffic from 2,000 simulated users.

.DESCRIPTION
    Keep it running while the pipeline rolls out the feature flag. Every 30 seconds, it shows how
    many requests got the Beta feature and how many requests failed. Press Ctrl+C to stop.
#>
param(
    # Requests per second that the traffic generator sends.
    [int] $RequestsPerSecond = 10
)

. (Join-Path $PSScriptRoot 'scripts/common.ps1')

$settings = Get-DemoSettings

if (-not (Get-Command dotnet -ErrorAction Ignore)) {
    throw 'Install the .NET 10 SDK: https://dotnet.microsoft.com/download'
}

$webApp = Join-Path $RepoRoot 'app/WebApp'
$trafficGenerator = Join-Path $RepoRoot 'app/TrafficGenerator'

Write-Host 'Building the app...'

foreach ($project in $webApp, $trafficGenerator) {
    $output = dotnet build $project --nologo --verbosity quiet 2>&1

    if ($LASTEXITCODE -ne 0) {
        $output | Write-Host
        throw "Couldn't build $project."
    }
}

$webAppProcess = Start-Process dotnet -ArgumentList 'run', '--no-build', '--project', "`"$webApp`"" -NoNewWindow -PassThru -Environment @{
    AppConfiguration__Endpoint = $settings.appConfigurationEndpoint
    APPLICATIONINSIGHTS_CONNECTION_STRING = $settings.appInsightsConnectionString
    # Use your Azure CLI sign-in, which setup.ps1 gave access to the App Configuration store.
    AZURE_TOKEN_CREDENTIALS = 'AzureCliCredential'
    AZURE_TENANT_ID = $settings.tenantId
}

try {
    $deadline = (Get-Date).AddMinutes(2)

    while ($true) {
        try {
            Invoke-WebRequest http://localhost:5080/healthz -TimeoutSec 2 | Out-Null
            break
        }
        catch {
            if ($webAppProcess.HasExited) {
                throw 'The web app stopped. See the errors above.'
            }

            if ((Get-Date) -gt $deadline) {
                throw 'The web app didn''t start in 2 minutes.'
            }

            Start-Sleep -Seconds 2
        }
    }

    dotnet run --no-build --project $trafficGenerator -- http://localhost:5080 $RequestsPerSecond
}
finally {
    if (-not $webAppProcess.HasExited) {
        $webAppProcess.Kill($true)
    }
}
