#Requires -Version 7.4
<#
.SYNOPSIS
    Shows the rollout percentage of the Beta feature flag, the simulated bug, the guardrail alert,
    and the latest pipeline run.
#>
param(
    # Refresh every minute until you press Ctrl+C.
    [switch] $Watch
)

. (Join-Path $PSScriptRoot 'scripts/common.ps1')

$settings = Get-DemoSettings
Connect-DemoAzureDevOps $settings

function Get-Status {
    # One request to App Configuration gets both the feature flag and the bug setting.
    $keyValues = @(Invoke-Az appconfig kv list --endpoint $settings.appConfigurationEndpoint --auth-mode login)
    $flag = $keyValues | Where-Object { $_.key -eq ".appconfig.featureflag/$FeatureFlagName" } | ForEach-Object { $_.value | ConvertFrom-Json -AsHashtable }
    $targeting = $flag.conditions.client_filters | Where-Object { $_.name -eq 'Microsoft.Targeting' } | Select-Object -First 1

    $alerts = (Invoke-AzureResourceManager -Tenant $settings.tenantId -Path ("/subscriptions/$($settings.subscriptionId)/providers/Microsoft.AlertsManagement/alerts" +
        "?api-version=2019-05-05-preview&monitorCondition=Fired&timeRange=30d&alertRule=$([uri]::EscapeDataString($settings.alertRuleId))")).value

    $run = (Invoke-AzureDevOps "$($settings.projectId)/_apis/pipelines/$($settings.pipelineId)/runs").value | Sort-Object { $_.id } -Descending | Select-Object -First 1
    $stages = $run ? ((Invoke-AzureDevOps "$($settings.projectId)/_apis/build/builds/$($run.id)/timeline").records | Where-Object { $_.type -eq 'Stage' } | Sort-Object { $_.order }) : @()

    return @{
        Enabled = $flag.enabled
        Percentage = $targeting.parameters.Audience.DefaultRolloutPercentage
        Bug = ($keyValues | Where-Object { $_.key -eq $BugSettingKey }).value -eq 'true'
        AlertFiredAt = $alerts | Where-Object { $_ } | ForEach-Object { ([datetimeoffset]$_.properties.essentials.startDateTime).ToLocalTime() } | Sort-Object | Select-Object -Last 1
        Run = $run
        Stages = $stages
    }
}

function Write-Row([string] $Name, [string] $Value, [string] $Color = 'Gray') {
    Write-Host ('  {0,-22}' -f $Name) -NoNewline
    Write-Host $Value -ForegroundColor $Color
}

function Get-ResultColor([string] $Result) {
    switch ($Result) {
        'succeeded' { 'Green' }
        'failed' { 'Red' }
        'in progress' { 'Cyan' }
        default { 'Gray' }
    }
}

do {
    $status = Get-Status

    if ($Watch -and -not [Console]::IsOutputRedirected) {
        Clear-Host
    }

    Write-Host "Status at $(Get-Date -Format 'HH:mm:ss')" -ForegroundColor Cyan

    if ($status.Enabled -and $null -ne $status.Percentage) {
        Write-Row "$FeatureFlagName feature flag" "rolled out to $($status.Percentage)% of users"
    }
    else {
        Write-Row "$FeatureFlagName feature flag" 'off'
    }

    Write-Row 'Simulated bug' ($status.Bug ? 'on' : 'off') ($status.Bug ? 'Yellow' : 'Gray')

    if ($status.AlertFiredAt) {
        Write-Row 'Guardrail alert' "fired at $($status.AlertFiredAt.ToString('HH:mm'))" 'Red'
    }
    else {
        Write-Row 'Guardrail alert' 'not fired' 'Green'
    }

    if ($status.Run) {
        $result = $status.Run.state -eq 'completed' ? $status.Run.result : 'in progress'
        Write-Row 'Latest pipeline run' "$($status.Run.name) $result" (Get-ResultColor $result)

        foreach ($stage in $status.Stages) {
            $stageResult = switch ($stage.state) {
                'completed' { $stage.result }
                'inProgress' { 'in progress' }
                default { 'not started' }
            }

            Write-Row "  $($stage.name)" $stageResult (Get-ResultColor $stageResult)
        }

        Write-Row '' "$($settings.organization)/$([uri]::EscapeDataString($settings.project))/_build/results?buildId=$($status.Run.id)"
    }
    else {
        Write-Row 'Latest pipeline run' "none yet. Run it at $($settings.pipelineUrl)"
    }

    if ($Watch) {
        Write-Host ''
        Write-Host 'Refreshes every minute. Press Ctrl+C to stop.'
        Start-Sleep -Seconds 60
    }
} while ($Watch)
