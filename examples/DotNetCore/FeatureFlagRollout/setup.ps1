#Requires -Version 7.4
<#
.SYNOPSIS
    Sets up the feature flag rollout demo in Azure and Azure DevOps.

.DESCRIPTION
    The wizard asks for an Azure subscription and an Azure DevOps organization, and then creates:

    - Azure: a resource group with an App Configuration store, Application Insights, the guardrail
      alert rule, and a managed identity for the pipeline.
    - Azure DevOps: a project with the rollout pipeline, a service connection, and an environment.

    It asks only for values that you don't pass as parameters. If the setup stops partway,
    run the script again to finish it.

.EXAMPLE
    ./setup.ps1

.EXAMPLE
    ./setup.ps1 -Organization https://dev.azure.com/contoso -Location westus2 -Yes
#>
[CmdletBinding()]
param(
    # Azure subscription name or ID. The default is the current subscription of the Azure CLI.
    [string] $Subscription,

    # Azure region of the resources. The default is eastus.
    [string] $Location,

    # Name of a new resource group for the demo.
    [string] $ResourceGroup,

    # URL of your Azure DevOps organization, such as https://dev.azure.com/contoso.
    [string] $Organization,

    # Name of a new Azure DevOps project for the demo.
    [string] $Project,

    # Pricing tier of the App Configuration store. The default is free, or developer if you
    # already have three free stores in the region.
    [ValidateSet('free', 'developer')]
    [string] $AppConfigurationSku,

    # Azure CLI configuration folder of a sign-in to use for Azure DevOps, if Azure DevOps needs a
    # different account than Azure. Without it, the wizard offers to sign you in.
    [string] $AzureDevOpsConfigDir,

    # Use the default answers and don't ask for confirmation.
    [switch] $Yes
)

. (Join-Path $PSScriptRoot 'scripts/common.ps1')

$Unattended = $Yes.IsPresent
$settings = Read-Settings

Write-Host 'Feature flag rollout demo setup' -ForegroundColor Cyan
Write-Host 'This wizard creates Azure resources and an Azure DevOps project for the demo. It takes about 5 minutes.'

if (-not (Get-Command az -ErrorAction Ignore)) {
    throw 'Install the Azure CLI: https://learn.microsoft.com/cli/azure/install-azure-cli'
}

#region Ask for the settings

Write-Section 'Azure'

$account = try { Invoke-Az account show } catch { $null }

if (-not $account) {
    Write-Detail 'Sign in to Azure.'
    Invoke-AzLogin
    $account = Invoke-Az account show
}

Write-Detail "Signed in to Azure as $($account.user.name)."

$requestedSubscription = Get-FirstValue $Subscription $settings.subscriptionId

if ($requestedSubscription) {
    $azureSubscription = Invoke-Az account show --subscription $requestedSubscription
}
else {
    $azureSubscription = $account
    Write-Detail "Subscription: $($account.name) ($($account.id))"

    while (-not (Read-Confirmation 'Use this subscription?')) {
        $answer = Read-Answer 'Subscription name or ID'

        try {
            $azureSubscription = Invoke-Az account show --subscription $answer
            break
        }
        catch {
            Write-Caution "Couldn't find the subscription $answer."
        }
    }
}

# The app and the scripts use the current subscription of the Azure CLI.
if ($azureSubscription.id -ne $account.id) {
    Invoke-Az account set --subscription $azureSubscription.id | Out-Null
    Write-Detail "Switched the Azure CLI to the subscription $($azureSubscription.name)."
}

$locations = Invoke-Az account list-locations
$locationName = Get-FirstValue $Location $settings.location

if (-not $locationName) {
    $locationName = Read-Answer 'Azure region' 'eastus' 'Location'
}

while (-not ($matchedLocation = $locations | Where-Object { $_.name -eq $locationName -or $_.displayName -eq $locationName } | Select-Object -First 1)) {
    Write-Caution "$locationName isn't an Azure region. Use a region name such as eastus."

    if ($Location -or $Unattended) {
        throw "$locationName isn't an Azure region."
    }

    $locationName = Read-Answer 'Azure region' 'eastus' 'Location'
}

$locationName = $matchedLocation.name
$resourceGroupName = Get-FirstValue $ResourceGroup $settings.resourceGroup

if (-not $resourceGroupName) {
    $resourceGroupName = Read-Answer 'Resource group' 'rg-feature-flag-rollout-demo' 'ResourceGroup'
}

# Use a new resource group, because cleanup.ps1 deletes it.
while ($resourceGroupName -ne $settings.resourceGroup -and (Invoke-Az group exists --name $resourceGroupName --subscription $azureSubscription.id)) {
    Write-Caution "The resource group $resourceGroupName already exists. Use a new one, because cleanup.ps1 deletes it."

    if ($ResourceGroup -or $Unattended) {
        throw "The resource group $resourceGroupName already exists."
    }

    $resourceGroupName = Read-Answer 'Resource group' $null 'ResourceGroup'
}

Write-Section 'Azure DevOps'

$organizationUrl = Get-FirstValue $Organization $settings.organization

if (-not $organizationUrl) {
    $organizationUrl = Read-Answer 'Organization URL, such as https://dev.azure.com/contoso' $null 'Organization'
}

$organizationUrl = $organizationUrl.Trim()

if ($organizationUrl -notmatch '^https?://') {
    $organizationUrl = "https://dev.azure.com/$organizationUrl"
}

# Keep only the organization part of URLs such as https://dev.azure.com/contoso/project.
if ($organizationUrl -match '^(https://dev\.azure\.com/[^/]+|https://[^/]+\.visualstudio\.com)') {
    $organizationUrl = $Matches[1]
}

$azureDevOpsTenantId = Get-AzureDevOpsTenant $organizationUrl
$azureDevOpsConfigDirectory = Get-FirstValue $AzureDevOpsConfigDir $settings.azureDevOpsConfigDir

try {
    $azureDevOpsUser = Connect-AzureDevOps -Organization $organizationUrl -TenantId $azureDevOpsTenantId -ConfigDir $azureDevOpsConfigDirectory
}
catch {
    if ($azureDevOpsConfigDirectory) {
        throw
    }

    Write-Caution "Your Azure CLI account can't access $organizationUrl."
    Write-Caution $_.Exception.Message

    if (-not (Read-Confirmation 'Sign in to Azure DevOps with another account?')) {
        throw "The setup needs access to $organizationUrl."
    }

    # Keep this sign-in separate from your Azure sign-in.
    $azureDevOpsConfigDirectory = Join-Path $StateFolder 'azure-devops-cli'
    Invoke-AzLogin -ConfigDir $azureDevOpsConfigDirectory -Tenant $azureDevOpsTenantId -AllowNoSubscriptions
    $azureDevOpsUser = Connect-AzureDevOps -Organization $organizationUrl -TenantId $azureDevOpsTenantId -ConfigDir $azureDevOpsConfigDirectory
}

Write-Detail "Signed in to Azure DevOps as $($azureDevOpsUser.providerDisplayName)."

$projectName = Get-FirstValue $Project $settings.project

if (-not $projectName) {
    $projectName = Read-Answer 'Project' 'feature-flag-rollout-demo' 'Project'
}

# Use a new project, because cleanup.ps1 deletes it.
while ($projectName -ne $settings.project -and (Invoke-AzureDevOps "_apis/projects/$([uri]::EscapeDataString($projectName))" -AllowNotFound)) {
    Write-Caution "The project $projectName already exists. Use a new one, because cleanup.ps1 deletes it."

    if ($Project -or $Unattended) {
        throw "The project $projectName already exists."
    }

    $projectName = Read-Answer 'Project' $null 'Project'
}

if ($projectName -ne $settings.project) {
    $permission = Invoke-AzureDevOps '_apis/security/permissionevaluationbatch' -Method Post -Body @{
        alwaysAllowAdministrators = $true
        evaluations = @(
            # The "Create new projects" permission of the organization.
            @{ securityNamespaceId = '3e65f728-f8bc-4ecd-8764-7e378b19bfa7'; token = 'NAMESPACE'; permissions = 4 }
        )
    }

    if (-not $permission.evaluations[0].value) {
        throw "You can't create projects in $organizationUrl. Ask an administrator of the organization for the permission, or use an organization that you own."
    }
}

# The pipeline runs on Microsoft-hosted agents.
$usage = Invoke-AzureDevOps '_apis/distributedtask/resourceusage?parallelismTag=Private&poolIsHosted=true&includeRunningRequests=false' -ApiVersion '7.1-preview.1'

if (-not $usage.resourceLimit.totalCount) {
    Write-Caution 'The organization has no Microsoft-hosted parallel jobs, so the pipeline can''t run until you get one.'
    Write-Caution 'See https://learn.microsoft.com/azure/devops/pipelines/licensing/concurrent-jobs'

    if (-not (Read-Confirmation 'Continue anyway?')) {
        return
    }
}

$sku = Get-FirstValue $AppConfigurationSku $settings.appConfigurationSku

if (-not $sku) {
    # You can have up to three free stores in each region of a subscription.
    $freeStores = @(Invoke-Az appconfig list --subscription $azureSubscription.id | Where-Object { $_.sku.name -eq 'free' -and $_.location -eq $locationName })
    $sku = $freeStores.Count -lt 3 ? 'free' : 'developer'
}

Write-Section 'Review'
Write-Detail "Azure subscription     $($azureSubscription.name)"
Write-Detail "Resource group         $resourceGroupName ($locationName)"
Write-Detail "App Configuration      $sku tier"
Write-Detail "Azure DevOps project   $organizationUrl/$projectName"

if (-not (Read-Confirmation 'Create these resources?')) {
    return
}

$settings.subscriptionId = $azureSubscription.id
$settings.tenantId = $azureSubscription.tenantId
$settings.location = $locationName
$settings.resourceGroup = $resourceGroupName
$settings.appConfigurationSku = $sku
$settings.suffix ??= -join ((48..57) + (97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
$settings.organization = $organizationUrl
$settings.azureDevOpsTenantId = $azureDevOpsTenantId
$settings.azureDevOpsConfigDir = $azureDevOpsConfigDirectory
$settings.project = $projectName
Save-Settings $settings

#endregion

#region Azure

Write-Section 'Creating the Azure resources'

Write-Detail "Resource group $resourceGroupName"
Invoke-Az group create --name $resourceGroupName --location $locationName --subscription $settings.subscriptionId | Out-Null

if ($account.user.type -eq 'user') {
    $principalId = (Invoke-Az ad signed-in-user show).id
    $principalType = 'User'
}
else {
    $principalId = (Invoke-Az ad sp show --id $account.user.name).id
    $principalType = 'ServicePrincipal'
}

Write-Detail 'App Configuration, Application Insights, the alert rule, and the pipeline identity. This takes about 2 minutes.'
$deployment = Invoke-Az deployment group create `
    --subscription $settings.subscriptionId `
    --resource-group $resourceGroupName `
    --name feature-flag-rollout-demo `
    --template-file (Join-Path $RepoRoot 'infra/main.bicep') `
    --parameters suffix=$($settings.suffix) appConfigurationSku=$sku developerPrincipalId=$principalId developerPrincipalType=$principalType

$outputs = $deployment.properties.outputs
$settings.appConfigurationName = $outputs.appConfigurationName.value
$settings.appConfigurationEndpoint = $outputs.appConfigurationEndpoint.value
$settings.appInsightsConnectionString = $outputs.appInsightsConnectionString.value
$settings.alertRuleId = $outputs.alertRuleId.value
$settings.pipelineIdentityName = $outputs.pipelineIdentityName.value
$settings.pipelineIdentityClientId = $outputs.pipelineIdentityClientId.value
Save-Settings $settings

Write-Detail "The $FeatureFlagName feature flag and the demo settings"
$deadline = (Get-Date).AddMinutes(15)
$waiting = $false

# If you run the setup again, keep the current state of the demo.
$flagExists = try {
    [bool](Invoke-Az appconfig kv show --endpoint $settings.appConfigurationEndpoint --auth-mode login --key ".appconfig.featureflag/$FeatureFlagName")
}
catch {
    $false
}

while (-not $flagExists) {
    try {
        Invoke-Az appconfig kv import `
            --endpoint $settings.appConfigurationEndpoint --auth-mode login `
            --source file --path (Join-Path $RepoRoot 'infra/app-configuration.json') --format json --separator : `
            --yes | Out-Null
        break
    }
    catch {
        # A new role assignment can take a few minutes to take effect.
        if ((Get-Date) -gt $deadline -or $_.Exception.Message -notmatch 'Forbidden|403|Unauthorized|401|getaddrinfo|resol') {
            throw
        }

        if (-not $waiting) {
            Write-Detail 'Waiting for your access to the App Configuration store. This can take a few minutes.'
            $waiting = $true
        }

        Start-Sleep -Seconds 20
    }
}

#endregion

#region Azure DevOps

Write-Section 'Creating the Azure DevOps project'

Write-Detail "Project $projectName"
$azureDevOpsProject = Invoke-AzureDevOps "_apis/projects/$([uri]::EscapeDataString($projectName))" -AllowNotFound

if (-not $azureDevOpsProject) {
    $process = (Invoke-AzureDevOps '_apis/process/processes').value | Where-Object { $_.isDefault } | Select-Object -First 1
    $operation = Invoke-AzureDevOps '_apis/projects' -Method Post -Body @{
        name = $projectName
        description = 'Rolls out a feature flag in steps, and rolls it back if a guardrail alert fires.'
        visibility = 'private'
        capabilities = @{
            versioncontrol = @{ sourceControlType = 'Git' }
            processTemplate = @{ templateTypeId = $process.id }
        }
    }
    Wait-AzureDevOpsOperation $operation.id
    $azureDevOpsProject = Invoke-AzureDevOps "_apis/projects/$([uri]::EscapeDataString($projectName))"
}

$projectId = $azureDevOpsProject.id
$settings.projectId = $projectId
Save-Settings $settings

Write-Detail 'Pipeline files'
$repository = (Invoke-AzureDevOps "$projectId/_apis/git/repositories").value | Select-Object -First 1
$repositoryPath = "$projectId/_apis/git/repositories/$($repository.id)"
$pipelineFiles = [ordered]@{}

foreach ($file in 'pipelines/beta-rollout.yml', 'pipelines/templates/rollout-step.yml', 'pipelines/templates/set-rollout-percentage.yml') {
    # Fill in the placeholders of the tutorial's pipeline files.
    $content = (Get-Content (Join-Path $RepoRoot $file) -Raw) -replace "`r`n", "`n"
    $content = $content.Replace('<service-connection-name>', $ServiceConnectionName)
    $content = $content.Replace('<app-configuration-endpoint>', $settings.appConfigurationEndpoint)
    $content = $content.Replace('<resource-group>', $resourceGroupName)
    $pipelineFiles[$file] = $content
}

$main = (Invoke-AzureDevOps "$repositoryPath/refs?filter=heads/main").value | Select-Object -First 1
$changes = @()

foreach ($file in $pipelineFiles.Keys) {
    $existing = $main ? (Invoke-AzureDevOps "$repositoryPath/items?path=/$file&includeContent=true&%24format=json" -AllowNotFound) : $null

    if ($existing -and $existing.content -eq $pipelineFiles[$file]) {
        continue
    }

    $changes += @{
        changeType = $existing ? 'edit' : 'add'
        item = @{ path = "/$file" }
        newContent = @{ content = $pipelineFiles[$file]; contentType = 'rawtext' }
    }
}

if ($changes) {
    Invoke-AzureDevOps "$repositoryPath/pushes" -Method Post -Body @{
        refUpdates = @(@{ name = 'refs/heads/main'; oldObjectId = $main ? $main.objectId : ('0' * 40) })
        commits = @(@{ comment = 'Add the Beta rollout pipeline'; changes = $changes })
    } | Out-Null
}

Write-Detail "Service connection $ServiceConnectionName"
$serviceConnection = (Invoke-AzureDevOps "$projectId/_apis/serviceendpoint/endpoints?endpointNames=$ServiceConnectionName").value | Select-Object -First 1

if (-not $serviceConnection) {
    # Workload identity federation with the managed identity, so there's no secret to manage.
    $serviceConnection = Invoke-AzureDevOps '_apis/serviceendpoint/endpoints' -Method Post -Body @{
        name = $ServiceConnectionName
        type = 'AzureRM'
        url = 'https://management.azure.com/'
        data = @{
            environment = 'AzureCloud'
            scopeLevel = 'Subscription'
            subscriptionId = $settings.subscriptionId
            subscriptionName = $azureSubscription.name
            creationMode = 'Manual'
        }
        authorization = @{
            scheme = 'WorkloadIdentityFederation'
            parameters = @{
                tenantid = $settings.tenantId
                serviceprincipalid = $settings.pipelineIdentityClientId
            }
        }
        isShared = $false
        isReady = $true
        serviceEndpointProjectReferences = @(
            @{ projectReference = @{ id = $projectId; name = $projectName }; name = $ServiceConnectionName }
        )
    }
}

Invoke-Az identity federated-credential create `
    --subscription $settings.subscriptionId `
    --resource-group $resourceGroupName `
    --identity-name $settings.pipelineIdentityName `
    --name azure-devops `
    --issuer $serviceConnection.authorization.parameters.workloadIdentityFederationIssuer `
    --subject $serviceConnection.authorization.parameters.workloadIdentityFederationSubject `
    --audiences api://AzureADTokenExchange | Out-Null

Write-Detail "Environment $EnvironmentName"
$environment = (Invoke-AzureDevOps "$projectId/_apis/distributedtask/environments?name=$EnvironmentName").value | Select-Object -First 1

if (-not $environment) {
    $environment = Invoke-AzureDevOps "$projectId/_apis/distributedtask/environments" -Method Post -Body @{
        name = $EnvironmentName
        description = 'Add approvals and checks here to control the rollout.'
    }
}

Write-Detail "Pipeline $PipelineName"
$pipeline = (Invoke-AzureDevOps "$projectId/_apis/pipelines").value | Where-Object { $_.name -eq $PipelineName } | Select-Object -First 1

if (-not $pipeline) {
    $pipeline = Invoke-AzureDevOps "$projectId/_apis/pipelines" -Method Post -Body @{
        name = $PipelineName
        folder = '\'
        configuration = @{
            type = 'yaml'
            path = '/pipelines/beta-rollout.yml'
            repository = @{ id = $repository.id; name = $repository.name; type = 'azureReposGit' }
        }
    }
}

# Let the pipeline use the service connection, the environment, and the agent pool,
# so that its first run doesn't wait for you to permit them.
$queue = (Invoke-AzureDevOps "$projectId/_apis/distributedtask/queues?queueName=Azure%20Pipelines").value | Select-Object -First 1

foreach ($resource in @{ type = 'endpoint'; id = $serviceConnection.id }, @{ type = 'environment'; id = $environment.id }, @{ type = 'queue'; id = $queue.id }) {
    Invoke-AzureDevOps "$projectId/_apis/pipelines/pipelinePermissions/$($resource.type)/$($resource.id)" -Method Patch -ApiVersion '7.1-preview.1' -Body @{
        pipelines = @(@{ id = $pipeline.id; authorized = $true })
    } | Out-Null
}

$settings.pipelineId = $pipeline.id
$settings.pipelineUrl = "$organizationUrl/$([uri]::EscapeDataString($projectName))/_build?definitionId=$($pipeline.id)"
Save-Settings $settings

#endregion

Write-Section 'Setup is done. Try the demo:'
Write-Host @"

  1. Start the app and send it traffic. Keep it running.
       ./run-app.ps1

  2. Run the pipeline. Open the following page, and select Run pipeline.
       $($settings.pipelineUrl)
     The Beta feature has a bug, so the guardrail alert fires, and the pipeline
     rolls the feature back to 0%. This takes about 10 minutes.

  3. Fix the bug, and wait until the alert is resolved, about 30 minutes.
       ./set-bug.ps1 off
       ./status.ps1 -Watch
     Then run the pipeline again. It rolls the feature out to 100% in about 35 minutes.

  4. When you're done, delete the demo resources.
       ./cleanup.ps1

"@
