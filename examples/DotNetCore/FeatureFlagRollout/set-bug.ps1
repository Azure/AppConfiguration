#Requires -Version 7.4
<#
.SYNOPSIS
    Turns the simulated bug in the Beta feature on or off.

.DESCRIPTION
    When the bug is on, 20% of the requests that get the Beta feature fail. Other requests fail 1%
    of the time either way. The app picks up the change within 30 seconds.

.EXAMPLE
    ./set-bug.ps1 off
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('on', 'off')]
    [string] $State
)

. (Join-Path $PSScriptRoot 'scripts/common.ps1')

$settings = Get-DemoSettings

Invoke-Az appconfig kv set `
    --endpoint $settings.appConfigurationEndpoint --auth-mode login `
    --key $BugSettingKey --value ($State -eq 'on' ? 'true' : 'false') --yes | Out-Null

Write-Host "The simulated bug is $State. The app picks up the change within 30 seconds."

if ($State -eq 'off') {
    Write-Host 'Before you run the pipeline again, wait until ./status.ps1 shows that the guardrail alert isn''t fired. This takes about 30 minutes.'
}
