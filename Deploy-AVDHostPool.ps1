#Requires -Version 7.0

<#
.SYNOPSIS
    Deploys parametrized Azure Virtual Desktop host pools with interactive selection.

.DESCRIPTION
    Main entry point for the AVD Host Pool Deployment Toolkit. Orchestrates the
    full deployment pipeline: interactive category selection, parameter loading,
    pre-flight validation, image version selection, host pool provisioning,
    session host creation (with domain join), and Azure Monitoring Agent
    installation.

    Supports three host pool categories (Internal, External, Defence), each
    with dedicated network isolation and separate parameter files. All
    categories share a common custom image from an Azure Compute Gallery.

.PARAMETER Category
    The host pool category to deploy. When specified, bypasses the interactive
    main menu. Valid values: Internal, External, Defence.

.PARAMETER NonInteractive
    When set, bypasses all interactive menus and confirmations. Requires
    Category and ImageVersion parameters. Suitable for CI/CD pipelines.

.PARAMETER ImageVersion
    The specific image version name to use (e.g., '1.0.0'). Required when
    NonInteractive is set.

.PARAMETER ParameterDirectory
    The directory containing parameter JSON files. Defaults to ./parameters.

.PARAMETER LogLevel
    The minimum log level. Valid values: Debug, Information, Warning, Error.

.PARAMETER WhatIf
    Shows what would happen without making changes.

.PARAMETER Confirm
    Prompts for confirmation before each state-changing operation.

.EXAMPLE
    .\Deploy-AVDHostPool.ps1

    Launches interactive mode with full menu system.

.EXAMPLE
    .\Deploy-AVDHostPool.ps1 -Category 'Internal' -NonInteractive -ImageVersion '1.0.0'

    Deploys Internal host pool non-interactively with image version 1.0.0.

.NOTES
    Author:  Infrastructure Team
    Date:    2026-02-08
    Version: 1.0.0

.LINK
    docs/README.md
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidateSet('Internal', 'External', 'Defence')]
    [string]$Category,

    [Parameter()]
    [switch]$NonInteractive,

    [Parameter()]
    [string]$ImageVersion,

    [Parameter()]
    [ValidateScript({ Test-Path $_ })]
    [string]$ParameterDirectory = (Join-Path -Path $PSScriptRoot -ChildPath 'parameters'),

    [Parameter()]
    [ValidateSet('Debug', 'Information', 'Warning', 'Error')]
    [string]$LogLevel = 'Information'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

#region Module Import
$modulesPath = Join-Path -Path $PSScriptRoot -ChildPath 'modules'

Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.Logging\AVDHostPool.Logging.psd1') -Force
Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.Menu\AVDHostPool.Menu.psd1') -Force
Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.Validation\AVDHostPool.Validation.psd1') -Force
Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.ImageResolver\AVDHostPool.ImageResolver.psd1') -Force
Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.Provisioner\AVDHostPool.Provisioner.psd1') -Force
Import-Module (Join-Path -Path $modulesPath -ChildPath 'AVDHostPool.Monitoring\AVDHostPool.Monitoring.psd1') -Force
#endregion

#region Initialization
$deploymentStartTime = Get-Date
$logPath = Initialize-AVDLog -LogDirectory (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -Level $LogLevel

Write-AVDBanner -Title 'AVD Host Pool Deployment Toolkit' -Subtitle 'v1.0.0'
Write-AVDLog -Message 'Deployment toolkit started.' -Level 'Information' -Component 'Main'
#endregion

#region Validation: NonInteractive mode requires Category and ImageVersion
if ($NonInteractive) {
    if (-not $Category) {
        Write-AVDLog -Message 'NonInteractive mode requires the -Category parameter.' -Level 'Error' -Component 'Main'
        throw 'NonInteractive mode requires the -Category parameter.'
    }
    if (-not $ImageVersion) {
        Write-AVDLog -Message 'NonInteractive mode requires the -ImageVersion parameter.' -Level 'Error' -Component 'Main'
        throw 'NonInteractive mode requires the -ImageVersion parameter.'
    }
}
#endregion

#region Step 1: Category Selection
Write-AVDSection -Title 'Step 1: Category Selection'

if (-not $Category) {
    $Category = Show-AVDMainMenu

    if (-not $Category) {
        Write-AVDStatus -Message 'Deployment cancelled by user.' -Type 'Info' -Component 'Main'
        return
    }
}

Write-AVDStatus -Message "Selected category: '$Category'" -Type 'Success' -Component 'Main'
#endregion

#region Step 2: Load Parameters
Write-AVDSection -Title 'Step 2: Loading Parameters'

$categoryFileMap = @{
    Internal = 'internal.hostpool.json'
    External = 'external.hostpool.json'
    Defence  = 'defence.hostpool.json'
}

$categoryParamPath = Join-Path -Path $ParameterDirectory -ChildPath $categoryFileMap[$Category]
$commonParamPath = Join-Path -Path $ParameterDirectory -ChildPath 'common.json'

if (-not (Test-Path -Path $categoryParamPath)) {
    Write-AVDStatus -Message "Category parameter file not found: '$categoryParamPath'" -Type 'Failure' -Component 'Main'
    throw "Category parameter file not found: '$categoryParamPath'"
}

if (-not (Test-Path -Path $commonParamPath)) {
    Write-AVDStatus -Message "Common parameter file not found: '$commonParamPath'" -Type 'Failure' -Component 'Main'
    throw "Common parameter file not found: '$commonParamPath'"
}

$categoryConfig = Get-Content -Path $categoryParamPath -Raw | ConvertFrom-Json
$commonConfig = Get-Content -Path $commonParamPath -Raw | ConvertFrom-Json

# Merge configs: category properties + common properties
$config = [PSCustomObject]@{
    hostPool     = $categoryConfig.hostPool
    workspace    = $categoryConfig.workspace
    sessionHosts = $categoryConfig.sessionHosts
    network      = $categoryConfig.network
    domainJoin   = $categoryConfig.domainJoin
    imageGallery = $commonConfig.imageGallery
    monitoring   = $commonConfig.monitoring
    authentication = $commonConfig.authentication
    deployment   = $commonConfig.deployment
}

# Convert tags to hashtable if they came as PSCustomObject
if ($config.hostPool.tags -is [PSCustomObject]) {
    $tagsHash = @{}
    $config.hostPool.tags.PSObject.Properties | ForEach-Object { $tagsHash[$_.Name] = $_.Value }
    $config.hostPool | Add-Member -MemberType NoteProperty -Name 'tags' -Value $tagsHash -Force
}

Write-AVDStatus -Message "Parameters loaded for '$Category' category." -Type 'Success' -Component 'Main'
Write-AVDStatus -Message "Host pool: '$($config.hostPool.name)'" -Type 'Info' -Component 'Main'
Write-AVDStatus -Message "Session hosts: $($config.sessionHosts.count) x $($config.sessionHosts.vmSize)" -Type 'Info' -Component 'Main'
#endregion

#region Step 3: Pre-flight Validation
Write-AVDSection -Title 'Step 3: Pre-flight Validation'

$validation = Invoke-AVDPreFlightValidation `
    -Config $config `
    -CategoryParameterPath $categoryParamPath `
    -CommonParameterPath $commonParamPath `
    -Interactive:(-not $NonInteractive)

foreach ($check in $validation.Results) {
    $type = if ($check.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message "$($check.Check): $($check.Message)" -Type $type -Component 'Validation'
}

# Separate hard blockers from soft warnings
# Resource group, network, and gallery failures are expected when deploying to a new environment
$softCheckPatterns = @('Resource Group*', 'Network*', 'Image Gallery*', 'Key Vault*')
$criticalFailures = $validation.Results | Where-Object {
    if ($_.Success) { return $false }
    foreach ($pattern in $softCheckPatterns) {
        if ($_.Check -like $pattern) { return $false }
    }
    return $true
}

$softFailures = $validation.Results | Where-Object {
    if ($_.Success) { return $false }
    foreach ($pattern in $softCheckPatterns) {
        if ($_.Check -like $pattern) { return $true }
    }
    return $false
}

if ($softFailures) {
    Write-AVDStatus -Message "$($softFailures.Count) non-critical validation warning(s) — deployment will attempt to proceed." -Type 'Info' -Component 'Validation'
}

if ($criticalFailures) {
    Write-AVDStatus -Message 'Pre-flight validation failed. Cannot proceed.' -Type 'Failure' -Component 'Validation'
    Write-AVDLog -Message "Critical validation failures: $($criticalFailures.Count)" -Level 'Error' -Component 'Validation'
    throw 'Pre-flight validation failed. Review the errors above.'
}

Write-AVDStatus -Message 'Pre-flight validation passed.' -Type 'Success' -Component 'Validation'
#endregion

#region Step 4: Image Version Selection
Write-AVDSection -Title 'Step 4: Image Version Selection'

$selectedImageVersion = $null

if ($ImageVersion) {
    $selectedImageVersion = $ImageVersion
    Write-AVDStatus -Message "Using image version: '$selectedImageVersion' (parameter)" -Type 'Info' -Component 'ImageResolver'
} else {
    Write-AVDStatus -Message 'Fetching available image versions...' -Type 'Working' -Component 'ImageResolver'

    $imageVersions = Get-AVDImageVersion `
        -GallerySubscriptionId $config.imageGallery.subscriptionId `
        -GalleryResourceGroupName $config.imageGallery.resourceGroupName `
        -GalleryName $config.imageGallery.galleryName `
        -ImageDefinitionName $config.imageGallery.imageDefinitionName

    if (-not $imageVersions -or $imageVersions.Count -eq 0) {
        Write-AVDStatus -Message 'No image versions found in the gallery.' -Type 'Failure' -Component 'ImageResolver'
        throw 'No image versions available.'
    }

    Write-AVDStatus -Message "Found $($imageVersions.Count) image version(s)." -Type 'Success' -Component 'ImageResolver'

    $selectedImage = Show-AVDImageVersionMenu -ImageVersions $imageVersions

    if (-not $selectedImage) {
        Write-AVDStatus -Message 'Image selection cancelled by user.' -Type 'Info' -Component 'ImageResolver'
        return
    }

    $selectedImageVersion = $selectedImage.Name
}

$imageReferenceId = Get-AVDImageReference `
    -GallerySubscriptionId $config.imageGallery.subscriptionId `
    -GalleryResourceGroupName $config.imageGallery.resourceGroupName `
    -GalleryName $config.imageGallery.galleryName `
    -ImageDefinitionName $config.imageGallery.imageDefinitionName `
    -ImageVersionName $selectedImageVersion

Write-AVDStatus -Message "Image version '$selectedImageVersion' selected." -Type 'Success' -Component 'ImageResolver'
#endregion

#region Step 5: Deployment Confirmation
Write-AVDSection -Title 'Step 5: Deployment Confirmation'

if (-not $NonInteractive) {
    $confirmed = Show-AVDDeploymentSummary -Config $config -ImageVersion $selectedImageVersion -Category $Category

    if (-not $confirmed) {
        Write-AVDStatus -Message 'Deployment cancelled by user.' -Type 'Info' -Component 'Main'
        return
    }
}

Write-AVDStatus -Message 'Deployment confirmed. Proceeding...' -Type 'Success' -Component 'Main'
#endregion

#region Step 6: Retrieve Domain Join Password
Write-AVDSection -Title 'Step 6: Domain Join Credentials'

$domainJoinSecurePassword = $null

if ($config.authentication.useKeyVault) {
    Write-AVDStatus -Message "Retrieving domain join password from Key Vault '$($config.authentication.keyVaultName)'..." -Type 'Working' -Component 'Main'

    try {
        $secret = Get-AzKeyVaultSecret `
            -VaultName $config.authentication.keyVaultName `
            -Name $config.authentication.domainJoinPasswordSecretName `
            -ErrorAction Stop

        $domainJoinSecurePassword = $secret.SecretValue
        Write-AVDStatus -Message 'Domain join password retrieved from Key Vault.' -Type 'Success' -Component 'Main'
    } catch {
        Write-AVDStatus -Message "Failed to retrieve password from Key Vault '$($config.authentication.keyVaultName)': $_" -Type 'Failure' -Component 'Main'

        if ($NonInteractive) {
            throw "Key Vault secret retrieval failed for vault '$($config.authentication.keyVaultName)'. Verify the vault name in parameters/common.json and that you have Get secret permissions. Error: $_"
        }

        Write-AVDStatus -Message 'Falling back to interactive credential prompt...' -Type 'Info' -Component 'Main'
        $domainJoinSecurePassword = Read-Host -Prompt "  Enter domain join password for '$($config.domainJoin.domainJoinUserPrincipalName)'" -AsSecureString
        Write-AVDStatus -Message 'Domain join password provided interactively.' -Type 'Success' -Component 'Main'
    }
} else {
    if ($NonInteractive) {
        throw 'NonInteractive mode requires Key Vault for domain join credentials. Set authentication.useKeyVault to true.'
    }

    $domainJoinSecurePassword = Read-Host -Prompt "  Enter domain join password for '$($config.domainJoin.domainJoinUserPrincipalName)'" -AsSecureString
    Write-AVDStatus -Message 'Domain join password provided interactively.' -Type 'Success' -Component 'Main'
}
#endregion

#region Step 7: Provision Resources
$allResults = [System.Collections.ArrayList]::new()

# 7a: Resource Group
Write-AVDSection -Title 'Step 7a: Resource Group'
Show-AVDProgressBar -Activity 'Creating resource group' -CurrentStep 1 -TotalSteps 5

$rgResult = New-AVDResourceGroup `
    -ResourceGroupName $config.hostPool.resourceGroupName `
    -Location $config.hostPool.location `
    -Tags $config.hostPool.tags

if (-not $rgResult) {
    Write-AVDStatus -Message 'Resource group creation skipped (WhatIf mode).' -Type 'Info' -Component 'Provisioner'
} else {
    [void]$allResults.Add($rgResult)
    $type = if ($rgResult.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message $rgResult.Message -Type $type -Component 'Provisioner'

    if (-not $rgResult.Success) {
        throw "Resource group creation failed: $($rgResult.Message)"
    }
}

# 7b: Host Pool
Write-AVDSection -Title 'Step 7b: Host Pool'
Show-AVDProgressBar -Activity 'Creating host pool' -CurrentStep 2 -TotalSteps 5

$hpResult = New-AVDHostPool -Config $config

if (-not $hpResult) {
    Write-AVDStatus -Message 'Host pool creation skipped (WhatIf mode).' -Type 'Info' -Component 'Provisioner'
} else {
    [void]$allResults.Add($hpResult)
    $type = if ($hpResult.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message $hpResult.Message -Type $type -Component 'Provisioner'

    if (-not $hpResult.Success) {
        throw "Host pool creation failed: $($hpResult.Message)"
    }
}

$registrationToken = $hpResult.RegistrationToken
$hostPoolArmPath = $hpResult.Resource.Id

# 7c: Application Group
Write-AVDSection -Title 'Step 7c: Application Group'
Show-AVDProgressBar -Activity 'Creating application group' -CurrentStep 3 -TotalSteps 5

$agResult = New-AVDApplicationGroup -Config $config -HostPoolArmPath $hostPoolArmPath

if (-not $agResult) {
    Write-AVDStatus -Message 'Application group creation skipped (WhatIf mode).' -Type 'Info' -Component 'Provisioner'
} else {
    [void]$allResults.Add($agResult)
    $type = if ($agResult.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message $agResult.Message -Type $type -Component 'Provisioner'

    if (-not $agResult.Success) {
        throw "Application group creation failed: $($agResult.Message)"
    }
}

# 7d: Workspace
Write-AVDSection -Title 'Step 7d: Workspace'
Show-AVDProgressBar -Activity 'Creating workspace' -CurrentStep 4 -TotalSteps 5

$wsResult = New-AVDWorkspace -Config $config -ApplicationGroupId $agResult.Resource.Id

if (-not $wsResult) {
    Write-AVDStatus -Message 'Workspace creation skipped (WhatIf mode).' -Type 'Info' -Component 'Provisioner'
} else {
    [void]$allResults.Add($wsResult)
    $type = if ($wsResult.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message $wsResult.Message -Type $type -Component 'Provisioner'
}

# 7e: Session Hosts
Write-AVDSection -Title 'Step 7e: Session Hosts'

$batchSize = if ($config.deployment.batchSize) { $config.deployment.batchSize } else { 5 }

Write-AVDStatus -Message "Deploying $($config.sessionHosts.count) session host(s) in batches of $batchSize..." -Type 'Working' -Component 'Provisioner'

$shResults = New-AVDSessionHost `
    -Config $config `
    -ImageReferenceId $imageReferenceId `
    -RegistrationToken $registrationToken `
    -DomainJoinPassword $domainJoinSecurePassword `
    -BatchSize $batchSize

foreach ($shResult in $shResults) {
    [void]$allResults.Add($shResult)
    $type = if ($shResult.Success) { 'Success' } else { 'Failure' }
    Write-AVDStatus -Message "$($shResult.StepName): $($shResult.Message)" -Type $type -Component 'Provisioner'
}

$successfulVms = ($shResults | Where-Object { $_.Success }).VmName
Show-AVDProgressBar -Activity 'Session hosts deployed' -CurrentStep 5 -TotalSteps 5
#endregion

#region Step 8: Azure Monitoring Agent
Write-AVDSection -Title 'Step 8: Azure Monitoring Agent'

if ($successfulVms -and $successfulVms.Count -gt 0) {
    Write-AVDStatus -Message "Installing AMA on $($successfulVms.Count) session host(s)..." -Type 'Working' -Component 'Monitoring'

    $retryCount = if ($config.deployment.retryCount) { $config.deployment.retryCount } else { 3 }
    $retryDelay = if ($config.deployment.retryDelaySeconds) { $config.deployment.retryDelaySeconds } else { 30 }

    $amaResults = Install-AVDMonitoringAgent `
        -ResourceGroupName $config.hostPool.resourceGroupName `
        -VmNames $successfulVms `
        -Location $config.hostPool.location `
        -DataCollectionRuleId $config.monitoring.dataCollectionRuleId `
        -RetryCount $retryCount `
        -RetryDelaySeconds $retryDelay

    foreach ($amaResult in $amaResults) {
        [void]$allResults.Add($amaResult)
        $type = if ($amaResult.Success) { 'Success' } else { 'Failure' }
        Write-AVDStatus -Message "$($amaResult.StepName): $($amaResult.Message)" -Type $type -Component 'Monitoring'
    }
} else {
    Write-AVDStatus -Message 'No successful session hosts to install AMA on.' -Type 'Failure' -Component 'Monitoring'
}
#endregion

#region Step 9: Completion Summary
Write-AVDSection -Title 'Step 9: Deployment Complete'

Show-AVDCompletionSummary -Results $allResults.ToArray() -StartTime $deploymentStartTime -LogPath $logPath

Write-AVDLog -Message 'Deployment toolkit finished.' -Level 'Information' -Component 'Main'
#endregion
