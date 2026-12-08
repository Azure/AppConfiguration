#Requires -Version 7.4
<#
.SYNOPSIS
    Deletes the Azure resource group and the Azure DevOps project that setup.ps1 created.
#>
param(
    # Don't ask for confirmation.
    [switch] $Yes
)

. (Join-Path $PSScriptRoot 'scripts/common.ps1')

$settings = Read-Settings

if (-not $settings.Count) {
    Write-Host 'There''s nothing to delete.'
    return
}

Write-Host 'This deletes:'

if ($settings.resourceGroup) {
    Write-Detail "The resource group $($settings.resourceGroup) and everything in it"
}

if ($settings.project) {
    Write-Detail "The Azure DevOps project $($settings.organization)/$($settings.project)"
}

if (-not $Yes -and -not (Read-Confirmation 'Delete them?' $false)) {
    return
}

if ($settings.project) {
    Connect-DemoAzureDevOps $settings
    $project = Invoke-AzureDevOps "_apis/projects/$([uri]::EscapeDataString($settings.project))" -AllowNotFound

    if ($project) {
        Write-Detail 'Deleting the Azure DevOps project...'
        $operation = Invoke-AzureDevOps "_apis/projects/$($project.id)" -Method Delete
        Wait-AzureDevOpsOperation $operation.id
    }
}

if ($settings.resourceGroup -and (Invoke-Az group exists --name $settings.resourceGroup --subscription $settings.subscriptionId)) {
    Write-Detail 'Deleting the resource group. This takes a few minutes...'
    Invoke-Az group delete --name $settings.resourceGroup --subscription $settings.subscriptionId --yes | Out-Null
}

Remove-Item $StateFolder -Recurse -Force
Write-Success 'Done.'
