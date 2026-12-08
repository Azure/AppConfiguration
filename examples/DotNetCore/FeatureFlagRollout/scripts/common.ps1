# Shared helpers for the demo scripts. The scripts dot-source this file.

Set-StrictMode -Version 1.0
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$script:RepoRoot = Split-Path $PSScriptRoot -Parent
$script:StateFolder = Join-Path $RepoRoot '.state'
$script:SettingsFile = Join-Path $StateFolder 'settings.json'

# Names that the demo uses. The pipeline files use the same feature flag and environment names.
$script:FeatureFlagName = 'Beta'
$script:BugSettingKey = 'Demo:SimulateBug'
$script:PipelineName = 'beta-rollout'
$script:EnvironmentName = 'production'
$script:ServiceConnectionName = 'azure-rollout-demo'

# When true, prompts use their default answers.
$script:Unattended = $false

$script:AzureDevOps = @{ Organization = $null; TenantId = $null; ConfigDir = $null }
$script:TokenCache = @{}

#region Console

function Write-Section([string] $Text) {
    Write-Host ''
    Write-Host $Text -ForegroundColor Cyan
}

function Write-Detail([string] $Text) {
    Write-Host "  $Text"
}

function Write-Success([string] $Text) {
    Write-Host "  $Text" -ForegroundColor Green
}

function Write-Caution([string] $Text) {
    Write-Host "  $Text" -ForegroundColor Yellow
}

function Read-Answer([string] $Prompt, [string] $Default, [string] $ParameterName) {
    if ($Unattended) {
        if ($Default) {
            return $Default
        }

        throw "Pass the -$ParameterName parameter."
    }

    $text = $Default ? "  $Prompt [$Default]" : "  $Prompt"

    while ($true) {
        $answer = Read-Host $text

        if (-not [string]::IsNullOrWhiteSpace($answer)) {
            return $answer.Trim()
        }

        if ($Default) {
            return $Default
        }
    }
}

function Read-Confirmation([string] $Prompt, [bool] $Default = $true) {
    if ($Unattended) {
        return $Default
    }

    $hint = $Default ? 'Y/n' : 'y/N'

    while ($true) {
        $answer = Read-Host "  $Prompt [$hint]"

        if ([string]::IsNullOrWhiteSpace($answer)) {
            return $Default
        }

        switch -Regex ($answer.Trim()) {
            '^(y|yes)$' { return $true }
            '^(n|no)$' { return $false }
        }
    }
}

#endregion

#region Settings

# Settings are saved in .state/settings.json, so the other scripts know what setup.ps1 created.
function Read-Settings {
    if (Test-Path $SettingsFile) {
        return Get-Content $SettingsFile -Raw | ConvertFrom-Json -AsHashtable
    }

    return [ordered]@{}
}

function Save-Settings([System.Collections.IDictionary] $Settings) {
    New-Item -ItemType Directory -Path $StateFolder -Force | Out-Null
    $Settings | ConvertTo-Json -Depth 5 | Set-Content -Path $SettingsFile -Encoding utf8
}

function Get-DemoSettings {
    $settings = Read-Settings

    if (-not $settings['pipelineId']) {
        throw 'The demo isn''t set up. Run ./setup.ps1 first.'
    }

    return $settings
}

function Get-FirstValue {
    return $args | Where-Object { $_ } | Select-Object -First 1
}

#endregion

#region Azure

# Runs an Azure CLI command and returns its JSON output as hashtables.
# On Windows, az is a batch file, so don't pass arguments that contain characters such as ( ) & | < >.
function Invoke-Az {
    $output = & az @args --only-show-errors --output json 2>&1
    $exitCode = $LASTEXITCODE
    $errors = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
    $text = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }) -join "`n"

    if ($exitCode -ne 0) {
        throw "az $($args[0..1] -join ' ') failed: $(($errors | ForEach-Object { $_.ToString() }) -join "`n")"
    }

    if ($text.Trim()) {
        try {
            return $text | ConvertFrom-Json -AsHashtable
        }
        catch {
            return $text
        }
    }
}

function Invoke-AzLogin([string] $ConfigDir, [string] $Tenant, [switch] $AllowNoSubscriptions) {
    $arguments = @('login', '--only-show-errors', '--output', 'none')

    if ($Tenant) {
        $arguments += '--tenant', $Tenant
    }

    if ($AllowNoSubscriptions) {
        $arguments += '--allow-no-subscriptions'
    }

    $previousConfigDir = $env:AZURE_CONFIG_DIR
    $previousLoginExperience = $env:AZURE_CORE_LOGIN_EXPERIENCE_V2

    try {
        if ($ConfigDir) {
            $env:AZURE_CONFIG_DIR = $ConfigDir
        }

        # Don't ask for a subscription; the wizard asks for it.
        $env:AZURE_CORE_LOGIN_EXPERIENCE_V2 = 'off'
        & az @arguments

        if ($LASTEXITCODE -ne 0) {
            throw 'Couldn''t sign in.'
        }
    }
    finally {
        $env:AZURE_CONFIG_DIR = $previousConfigDir
        $env:AZURE_CORE_LOGIN_EXPERIENCE_V2 = $previousLoginExperience
    }
}

function Get-AccessToken([string] $Resource, [string] $Tenant, [string] $ConfigDir) {
    $key = "$Resource|$Tenant|$ConfigDir"
    $cached = $TokenCache[$key]

    if ($cached -and $cached.ExpiresOn -gt [DateTimeOffset]::UtcNow.AddMinutes(5)) {
        return $cached.Token
    }

    $arguments = @('account', 'get-access-token', '--resource', $Resource)

    if ($Tenant) {
        $arguments += '--tenant', $Tenant
    }

    $previousConfigDir = $env:AZURE_CONFIG_DIR

    try {
        if ($ConfigDir) {
            $env:AZURE_CONFIG_DIR = $ConfigDir
        }

        $token = Invoke-Az @arguments
    }
    finally {
        $env:AZURE_CONFIG_DIR = $previousConfigDir
    }

    $TokenCache[$key] = @{
        Token = $token.accessToken
        ExpiresOn = [DateTimeOffset]::FromUnixTimeSeconds($token.expires_on)
    }

    return $token.accessToken
}

function Invoke-AzureResourceManager([string] $Path, [string] $Tenant) {
    $token = Get-AccessToken -Resource 'https://management.azure.com/' -Tenant $Tenant
    $response = Invoke-WebRequest -Uri "https://management.azure.com$Path" -Headers @{ Authorization = "Bearer $token" }

    return $response.Content | ConvertFrom-Json -AsHashtable
}

#endregion

#region Azure DevOps

# Returns the Microsoft Entra tenant of an Azure DevOps organization, or $null if the organization
# doesn't use one. Throws if the organization doesn't exist.
function Get-AzureDevOpsTenant([string] $Organization) {
    $response = Invoke-WebRequest -Uri "$Organization/_apis/connectionData" -SkipHttpErrorCheck `
        -Headers @{ 'X-TFS-FedAuthRedirect' = 'Suppress' }

    if ($response.StatusCode -eq 404) {
        throw "Couldn't find the Azure DevOps organization $Organization."
    }

    $tenant = $response.Headers['X-VSS-ResourceTenant'] | Select-Object -First 1

    if ($tenant -and $tenant -ne [guid]::Empty.ToString()) {
        return $tenant
    }
}

# Uses Microsoft Entra tokens from the Azure CLI, so you don't need a personal access token.
# Returns the signed-in Azure DevOps user.
function Connect-AzureDevOps([string] $Organization, [string] $TenantId, [string] $ConfigDir) {
    $AzureDevOps.Organization = $Organization
    $AzureDevOps.TenantId = $TenantId
    $AzureDevOps.ConfigDir = $ConfigDir

    $connection = Invoke-AzureDevOps '_apis/connectionData' -ApiVersion '7.1-preview'

    if (-not $connection.authenticatedUser.id -or $connection.authenticatedUser.id -eq [guid]::Empty.ToString()) {
        throw "You don't have access to $Organization."
    }

    return $connection.authenticatedUser
}

function Invoke-AzureDevOps {
    param(
        [Parameter(Mandatory)] [string] $Path,
        [string] $Method = 'Get',
        [object] $Body,
        [string] $ApiVersion = '7.1',
        [switch] $AllowNotFound
    )

    $token = Get-AccessToken -Resource '499b84ac-1321-427f-aa17-267ca6975798' -Tenant $AzureDevOps.TenantId -ConfigDir $AzureDevOps.ConfigDir
    $uri = "$($AzureDevOps.Organization)/$Path"
    $uri += ($uri.Contains('?') ? '&' : '?') + "api-version=$ApiVersion"

    $request = @{
        Method = $Method
        Uri = $uri
        Headers = @{
            Authorization = "Bearer $token"
            'X-TFS-FedAuthRedirect' = 'Suppress'
        }
    }

    if ($PSBoundParameters.ContainsKey('Body')) {
        $request.Body = ConvertTo-Json $Body -Depth 20 -Compress
        $request.ContentType = 'application/json; charset=utf-8'
    }

    try {
        $response = Invoke-WebRequest @request
    }
    catch [Microsoft.PowerShell.Commands.HttpResponseException] {
        $status = $_.Exception.Response.StatusCode

        if ($AllowNotFound -and $status -eq 'NotFound') {
            return $null
        }

        $details = $_.ErrorDetails.Message
        $message = try { ($details | ConvertFrom-Json -AsHashtable).message } catch { $details }
        throw "Azure DevOps returned $([int]$status) $status for $Method $($Path -replace '\?.*'): $message"
    }

    if ($response.Content) {
        return $response.Content | ConvertFrom-Json -AsHashtable
    }
}

function Wait-AzureDevOpsOperation([string] $OperationId) {
    $deadline = (Get-Date).AddMinutes(5)

    while ($true) {
        $operation = Invoke-AzureDevOps "_apis/operations/$OperationId"

        if ($operation.status -eq 'succeeded') {
            return
        }

        if ($operation.status -in 'failed', 'cancelled') {
            throw "Azure DevOps couldn't finish the operation: $($operation.resultMessage)"
        }

        if ((Get-Date) -gt $deadline) {
            throw 'Azure DevOps didn''t finish the operation in 5 minutes.'
        }

        Start-Sleep -Seconds 3
    }
}

function Connect-DemoAzureDevOps([System.Collections.IDictionary] $Settings) {
    Connect-AzureDevOps -Organization $Settings.organization -TenantId $Settings.azureDevOpsTenantId -ConfigDir $Settings.azureDevOpsConfigDir | Out-Null
}

#endregion
