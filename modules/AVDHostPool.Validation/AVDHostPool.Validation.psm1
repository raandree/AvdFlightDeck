#Requires -Version 7.0
#Requires -Modules Az.Accounts, Az.Network, Az.Compute, Az.Resources, Az.KeyVault

Set-StrictMode -Version Latest

function Test-AVDAzureConnection {
    <#
    .SYNOPSIS
        Validates that an active Azure connection exists.

    .DESCRIPTION
        Checks for an active Azure context. If no context exists and Interactive
        mode is enabled, prompts the user to authenticate. Returns a validation
        result object.

    .PARAMETER Interactive
        If set, prompts for interactive login when no context is found.

    .EXAMPLE
        $result = Test-AVDAzureConnection -Interactive

        Validates Azure connection with interactive login fallback.

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter()]
        [switch]$Interactive
    )

    try {
        $context = Get-AzContext -ErrorAction Stop

        if (-not $context) {
            if ($Interactive) {
                Write-Warning 'No Azure context found. Launching interactive login...'
                Connect-AzAccount -ErrorAction Stop | Out-Null
                $context = Get-AzContext -ErrorAction Stop
            } else {
                return [PSCustomObject]@{
                    Check   = 'Azure Connection'
                    Success = $false
                    Message = 'No Azure context found. Run Connect-AzAccount first.'
                }
            }
        }

        return [PSCustomObject]@{
            Check   = 'Azure Connection'
            Success = $true
            Message = "Connected as '$($context.Account.Id)' in subscription '$($context.Subscription.Name)'"
        }
    } catch {
        return [PSCustomObject]@{
            Check   = 'Azure Connection'
            Success = $false
            Message = "Azure authentication failed: $_"
        }
    }
}

function Test-AVDResourceGroup {
    <#
    .SYNOPSIS
        Validates that a resource group exists or can be created.

    .DESCRIPTION
        Checks whether the specified resource group exists in the current
        subscription. Returns a validation result object.

    .PARAMETER ResourceGroupName
        The name of the resource group to validate.

    .PARAMETER Location
        The Azure region. Used in the result message for creation guidance.

    .EXAMPLE
        $result = Test-AVDResourceGroup -ResourceGroupName 'rg-avd-prod' -Location 'westeurope'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Location
    )

    try {
        $rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue

        if ($rg) {
            return [PSCustomObject]@{
                Check   = "Resource Group '$ResourceGroupName'"
                Success = $true
                Message = "Exists in location '$($rg.Location)'"
            }
        }

        return [PSCustomObject]@{
            Check   = "Resource Group '$ResourceGroupName'"
            Success = $false
            Message = "Resource group does not exist. It will be created in '$Location'."
        }
    } catch {
        return [PSCustomObject]@{
            Check   = "Resource Group '$ResourceGroupName'"
            Success = $false
            Message = "Failed to check resource group: $_"
        }
    }
}

function Test-AVDNetwork {
    <#
    .SYNOPSIS
        Validates that the target VNet and subnet exist.

    .DESCRIPTION
        Looks up the specified VNet and subnet in the given resource group.
        Returns a validation result with success or failure details.

    .PARAMETER VnetResourceGroupName
        The resource group containing the VNet.

    .PARAMETER VnetName
        The name of the virtual network.

    .PARAMETER SubnetName
        The name of the subnet within the VNet.

    .EXAMPLE
        $result = Test-AVDNetwork -VnetResourceGroupName 'rg-net' -VnetName 'vnet-prod' -SubnetName 'snet-avd'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$VnetResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$VnetName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$SubnetName
    )

    try {
        $vnet = Get-AzVirtualNetwork -ResourceGroupName $VnetResourceGroupName -Name $VnetName -ErrorAction Stop
        $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $SubnetName }

        if (-not $subnet) {
            return [PSCustomObject]@{
                Check   = "Network '$VnetName/$SubnetName'"
                Success = $false
                Message = "VNet '$VnetName' exists but subnet '$SubnetName' was not found."
            }
        }

        return [PSCustomObject]@{
            Check   = "Network '$VnetName/$SubnetName'"
            Success = $true
            Message = "VNet and subnet validated. Subnet ID: '$($subnet.Id)'"
        }
    } catch {
        return [PSCustomObject]@{
            Check   = "Network '$VnetName/$SubnetName'"
            Success = $false
            Message = "Network validation failed: $_"
        }
    }
}

function Test-AVDImageGallery {
    <#
    .SYNOPSIS
        Validates access to the Azure Compute Gallery and image definition.

    .DESCRIPTION
        Switches to the gallery subscription if needed, validates the gallery
        and image definition exist, then switches back to the original
        subscription context.

    .PARAMETER GallerySubscriptionId
        The subscription ID containing the Compute Gallery.

    .PARAMETER GalleryResourceGroupName
        The resource group containing the Compute Gallery.

    .PARAMETER GalleryName
        The name of the Compute Gallery.

    .PARAMETER ImageDefinitionName
        The name of the image definition within the gallery.

    .EXAMPLE
        $result = Test-AVDImageGallery -GallerySubscriptionId '<id>' -GalleryResourceGroupName 'rg-gallery' -GalleryName 'gal_images' -ImageDefinitionName 'win11-avd'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GallerySubscriptionId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageDefinitionName
    )

    try {
        # Save current context
        $originalContext = Get-AzContext -ErrorAction Stop

        # Switch to gallery subscription if different
        if ($originalContext.Subscription.Id -ne $GallerySubscriptionId) {
            Set-AzContext -SubscriptionId $GallerySubscriptionId -ErrorAction Stop | Out-Null
        }

        $gallery = Get-AzGallery -ResourceGroupName $GalleryResourceGroupName -Name $GalleryName -ErrorAction Stop
        $imageDef = Get-AzGalleryImageDefinition -ResourceGroupName $GalleryResourceGroupName -GalleryName $GalleryName -Name $ImageDefinitionName -ErrorAction Stop

        # Switch back
        if ($originalContext.Subscription.Id -ne $GallerySubscriptionId) {
            Set-AzContext -SubscriptionId $originalContext.Subscription.Id -ErrorAction Stop | Out-Null
        }

        return [PSCustomObject]@{
            Check   = "Image Gallery '$GalleryName/$ImageDefinitionName'"
            Success = $true
            Message = "Gallery and image definition validated. OS: '$($imageDef.OsType)', State: '$($imageDef.ProvisioningState)'"
        }
    } catch {
        # Attempt to restore context
        try {
            if ($originalContext) {
                Set-AzContext -SubscriptionId $originalContext.Subscription.Id -ErrorAction SilentlyContinue | Out-Null
            }
        } catch {
            # Swallow restore error
        }

        return [PSCustomObject]@{
            Check   = "Image Gallery '$GalleryName/$ImageDefinitionName'"
            Success = $false
            Message = "Image gallery validation failed: $_"
        }
    }
}

function Test-AVDParameterFile {
    <#
    .SYNOPSIS
        Validates the structure and required fields of a parameter JSON file.

    .DESCRIPTION
        Loads a JSON parameter file and checks that all required sections and
        fields are present. Returns a validation result with details about any
        missing fields.

    .PARAMETER ParameterFilePath
        The full path to the JSON parameter file to validate.

    .PARAMETER ParameterType
        Whether this is a Category-specific or Common parameter file.

    .EXAMPLE
        $result = Test-AVDParameterFile -ParameterFilePath './parameters/internal.hostpool.json' -ParameterType 'Category'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path $_ })]
        [string]$ParameterFilePath,

        [Parameter()]
        [ValidateSet('Category', 'Common')]
        [string]$ParameterType = 'Category'
    )

    try {
        $content = Get-Content -Path $ParameterFilePath -Raw -ErrorAction Stop
        $config = $content | ConvertFrom-Json -ErrorAction Stop

        $missingFields = [System.Collections.ArrayList]::new()

        if ($ParameterType -eq 'Category') {
            $requiredSections = @{
                'hostPool'     = @('name', 'resourceGroupName', 'location', 'type', 'loadBalancerType', 'maxSessionLimit')
                'sessionHosts' = @('count', 'vmSize', 'namePrefix', 'osDiskType')
                'network'      = @('vnetResourceGroupName', 'vnetName', 'subnetName')
                'domainJoin'   = @('domainName', 'ouPath', 'domainJoinUserPrincipalName')
            }
        } else {
            $requiredSections = @{
                'imageGallery' = @('subscriptionId', 'resourceGroupName', 'galleryName', 'imageDefinitionName')
                'monitoring'   = @('logAnalyticsWorkspaceId', 'dataCollectionRuleId')
            }
        }

        foreach ($section in $requiredSections.Keys) {
            if (-not $config.PSObject.Properties.Name.Contains($section)) {
                [void]$missingFields.Add("Section '$section' is missing")
                continue
            }

            foreach ($field in $requiredSections[$section]) {
                $sectionObj = $config.$section
                if (-not $sectionObj.PSObject.Properties.Name.Contains($field)) {
                    [void]$missingFields.Add("Field '$section.$field' is missing")
                } elseif ([string]::IsNullOrWhiteSpace($sectionObj.$field.ToString())) {
                    [void]$missingFields.Add("Field '$section.$field' is empty")
                }
            }
        }

        if ($missingFields.Count -gt 0) {
            return [PSCustomObject]@{
                Check   = "Parameter File '$([System.IO.Path]::GetFileName($ParameterFilePath))'"
                Success = $false
                Message = "Validation errors: $($missingFields -join '; ')"
            }
        }

        return [PSCustomObject]@{
            Check   = "Parameter File '$([System.IO.Path]::GetFileName($ParameterFilePath))'"
            Success = $true
            Message = "All required fields present and valid."
        }
    } catch {
        return [PSCustomObject]@{
            Check   = "Parameter File '$([System.IO.Path]::GetFileName($ParameterFilePath))'"
            Success = $false
            Message = "Failed to parse parameter file: $_"
        }
    }
}

function Test-AVDKeyVault {
    <#
    .SYNOPSIS
        Validates access to the Azure Key Vault and the specified secret.

    .DESCRIPTION
        Checks that the Key Vault exists and that the current identity has
        permission to read the specified secret. Returns a validation result
        object.

    .PARAMETER KeyVaultName
        The name of the Key Vault.

    .PARAMETER SecretName
        The name of the secret to validate access to.

    .EXAMPLE
        $result = Test-AVDKeyVault -KeyVaultName 'kv-avd-secrets' -SecretName 'avd-domain-join-password'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$KeyVaultName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$SecretName
    )

    try {
        $secret = Get-AzKeyVaultSecret -VaultName $KeyVaultName -Name $SecretName -ErrorAction Stop

        if ($secret) {
            return [PSCustomObject]@{
                Check   = "Key Vault '$KeyVaultName'"
                Success = $true
                Message = "Key Vault accessible. Secret '$SecretName' exists."
            }
        }

        return [PSCustomObject]@{
            Check   = "Key Vault '$KeyVaultName'"
            Success = $false
            Message = "Secret '$SecretName' not found in Key Vault '$KeyVaultName'."
        }
    } catch {
        return [PSCustomObject]@{
            Check   = "Key Vault '$KeyVaultName'"
            Success = $false
            Message = "Key Vault validation failed: $_"
        }
    }
}

function Invoke-AVDPreFlightValidation {
    <#
    .SYNOPSIS
        Runs all pre-flight validation checks for an AVD deployment.

    .DESCRIPTION
        Executes a complete set of validation checks including Azure connection,
        resource group, network, image gallery, and parameter file validation.
        Returns an array of result objects and a boolean indicating overall
        success.

    .PARAMETER Config
        The merged configuration object (category + common parameters).

    .PARAMETER CategoryParameterPath
        Path to the category-specific parameter file.

    .PARAMETER CommonParameterPath
        Path to the common parameter file.

    .PARAMETER Interactive
        If set, allows interactive Azure login.

    .EXAMPLE
        $validation = Invoke-AVDPreFlightValidation -Config $config -CategoryParameterPath './params/internal.json' -CommonParameterPath './params/common.json'

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config,

        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path $_ })]
        [string]$CategoryParameterPath,

        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path $_ })]
        [string]$CommonParameterPath,

        [Parameter()]
        [switch]$Interactive
    )

    $results = [System.Collections.ArrayList]::new()

    # 1. Parameter file validation
    [void]$results.Add((Test-AVDParameterFile -ParameterFilePath $CategoryParameterPath -ParameterType 'Category'))
    [void]$results.Add((Test-AVDParameterFile -ParameterFilePath $CommonParameterPath -ParameterType 'Common'))

    # 2. Azure connection
    [void]$results.Add((Test-AVDAzureConnection -Interactive:$Interactive))

    # Only continue Azure checks if connected
    $connectionResult = $results | Where-Object { $_.Check -eq 'Azure Connection' }
    if ($connectionResult.Success) {
        # 3. Resource group
        [void]$results.Add((Test-AVDResourceGroup -ResourceGroupName $Config.hostPool.resourceGroupName -Location $Config.hostPool.location))

        # 4. Network
        [void]$results.Add((Test-AVDNetwork -VnetResourceGroupName $Config.network.vnetResourceGroupName -VnetName $Config.network.vnetName -SubnetName $Config.network.subnetName))

        # 5. Image gallery
        [void]$results.Add((Test-AVDImageGallery -GallerySubscriptionId $Config.imageGallery.subscriptionId -GalleryResourceGroupName $Config.imageGallery.resourceGroupName -GalleryName $Config.imageGallery.galleryName -ImageDefinitionName $Config.imageGallery.imageDefinitionName))

        # 6. Key Vault (if configured)
        if ($Config.authentication -and $Config.authentication.useKeyVault) {
            $kvResult = Test-AVDKeyVault -KeyVaultName $Config.authentication.keyVaultName -SecretName $Config.authentication.domainJoinPasswordSecretName
            [void]$results.Add($kvResult)
        }
    }

    $allPassed = ($results | Where-Object { -not $_.Success }).Count -eq 0

    return [PSCustomObject]@{
        Results   = $results
        AllPassed = $allPassed
    }
}
