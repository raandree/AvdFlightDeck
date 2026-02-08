#Requires -Version 7.0
#Requires -Modules Az.Accounts, Az.DesktopVirtualization, Az.Compute, Az.Network, Az.Resources

Set-StrictMode -Version Latest

function New-AVDResourceGroup {
    <#
    .SYNOPSIS
        Ensures the target resource group exists, creating it if necessary.

    .DESCRIPTION
        Checks for the existence of the specified resource group and creates it
        with the given location and tags if it does not exist. Supports WhatIf
        and Confirm for safe execution.

    .PARAMETER ResourceGroupName
        The name of the resource group.

    .PARAMETER Location
        The Azure region for the resource group.

    .PARAMETER Tags
        A hashtable of tags to apply to the resource group.

    .EXAMPLE
        New-AVDResourceGroup -ResourceGroupName 'rg-avd-prod' -Location 'westeurope' -Tags @{ Environment = 'Production' }

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Location,

        [Parameter()]
        [hashtable]$Tags = @{}
    )

    $existing = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue

    if ($existing) {
        Write-Verbose "Resource group '$ResourceGroupName' already exists."
        return [PSCustomObject]@{
            StepName = 'Resource Group'
            Success  = $true
            Message  = "Resource group '$ResourceGroupName' already exists in '$($existing.Location)'."
            Resource = $existing
        }
    }

    if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create Resource Group')) {
        try {
            $rg = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $Tags -ErrorAction Stop
            return [PSCustomObject]@{
                StepName = 'Resource Group'
                Success  = $true
                Message  = "Resource group '$ResourceGroupName' created in '$Location'."
                Resource = $rg
            }
        } catch {
            return [PSCustomObject]@{
                StepName = 'Resource Group'
                Success  = $false
                Message  = "Failed to create resource group '$ResourceGroupName': $_"
                Resource = $null
            }
        }
    }
}

function New-AVDHostPool {
    <#
    .SYNOPSIS
        Creates an AVD host pool with registration token.

    .DESCRIPTION
        Creates a new Azure Virtual Desktop host pool using the specified
        configuration. Generates a registration token for session host
        enrollment. If the host pool already exists, retrieves or regenerates
        the registration token.

    .PARAMETER Config
        The merged configuration object containing hostPool settings.

    .EXAMPLE
        $result = New-AVDHostPool -Config $mergedConfig

        Creates the host pool and returns the result with registration token.

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config
    )

    $hostPoolName = $Config.hostPool.name
    $resourceGroupName = $Config.hostPool.resourceGroupName

    if ($PSCmdlet.ShouldProcess($hostPoolName, 'Create AVD Host Pool')) {
        try {
            # Check if host pool already exists
            $existingPool = Get-AzWvdHostPool -ResourceGroupName $resourceGroupName -Name $hostPoolName -ErrorAction SilentlyContinue

            if ($existingPool) {
                Write-Verbose "Host pool '$hostPoolName' already exists. Generating new registration token."
                $tokenExpiry = (Get-Date).ToUniversalTime().AddHours(24)
                $token = New-AzWvdRegistrationInfo -ResourceGroupName $resourceGroupName -HostPoolName $hostPoolName -ExpirationTime $tokenExpiry -ErrorAction Stop

                return [PSCustomObject]@{
                    StepName          = 'Host Pool'
                    Success           = $true
                    Message           = "Host pool '$hostPoolName' already exists. New registration token generated."
                    RegistrationToken = $token.Token
                    Resource          = $existingPool
                }
            }

            # Create new host pool
            $splat = @{
                ResourceGroupName         = $resourceGroupName
                Name                      = $hostPoolName
                Location                  = $Config.hostPool.location
                HostPoolType              = $Config.hostPool.type
                LoadBalancerType          = $Config.hostPool.loadBalancerType
                MaxSessionLimit           = $Config.hostPool.maxSessionLimit
                PreferredAppGroupType     = $Config.hostPool.preferredAppGroupType
                ValidationEnvironment     = $Config.hostPool.validationEnvironment
                StartVMOnConnect          = $Config.hostPool.startVMOnConnect
                FriendlyName              = $Config.hostPool.friendlyName
                Description               = $Config.hostPool.description
                Tag                       = $Config.hostPool.tags
                ErrorAction               = 'Stop'
            }

            $hostPool = New-AzWvdHostPool @splat

            # Generate registration token
            $tokenExpiry = (Get-Date).ToUniversalTime().AddHours(24)
            $token = New-AzWvdRegistrationInfo -ResourceGroupName $resourceGroupName -HostPoolName $hostPoolName -ExpirationTime $tokenExpiry -ErrorAction Stop

            return [PSCustomObject]@{
                StepName          = 'Host Pool'
                Success           = $true
                Message           = "Host pool '$hostPoolName' created successfully."
                RegistrationToken = $token.Token
                Resource          = $hostPool
            }
        } catch {
            return [PSCustomObject]@{
                StepName          = 'Host Pool'
                Success           = $false
                Message           = "Failed to create host pool '$hostPoolName': $_"
                RegistrationToken = $null
                Resource          = $null
            }
        }
    }
}

function New-AVDApplicationGroup {
    <#
    .SYNOPSIS
        Creates a Desktop application group for the host pool.

    .DESCRIPTION
        Creates an AVD application group of type Desktop and associates it
        with the specified host pool.

    .PARAMETER Config
        The merged configuration object.

    .PARAMETER HostPoolArmPath
        The ARM resource path of the host pool.

    .EXAMPLE
        $result = New-AVDApplicationGroup -Config $config -HostPoolArmPath $hostPool.Id

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$HostPoolArmPath
    )

    $appGroupName = "$($Config.hostPool.name)-DAG"
    $resourceGroupName = $Config.hostPool.resourceGroupName

    if ($PSCmdlet.ShouldProcess($appGroupName, 'Create Application Group')) {
        try {
            $existing = Get-AzWvdApplicationGroup -ResourceGroupName $resourceGroupName -Name $appGroupName -ErrorAction SilentlyContinue

            if ($existing) {
                return [PSCustomObject]@{
                    StepName = 'Application Group'
                    Success  = $true
                    Message  = "Application group '$appGroupName' already exists."
                    Resource = $existing
                }
            }

            $splat = @{
                ResourceGroupName    = $resourceGroupName
                Name                 = $appGroupName
                Location             = $Config.hostPool.location
                HostPoolArmPath      = $HostPoolArmPath
                ApplicationGroupType = 'Desktop'
                FriendlyName         = "$($Config.hostPool.friendlyName) - Desktop"
                Tag                  = $Config.hostPool.tags
                ErrorAction          = 'Stop'
            }

            $appGroup = New-AzWvdApplicationGroup @splat

            return [PSCustomObject]@{
                StepName = 'Application Group'
                Success  = $true
                Message  = "Application group '$appGroupName' created."
                Resource = $appGroup
            }
        } catch {
            return [PSCustomObject]@{
                StepName = 'Application Group'
                Success  = $false
                Message  = "Failed to create application group '$appGroupName': $_"
                Resource = $null
            }
        }
    }
}

function New-AVDWorkspace {
    <#
    .SYNOPSIS
        Creates an AVD workspace and associates it with the application group.

    .DESCRIPTION
        Creates a new Azure Virtual Desktop workspace and links the specified
        application group to it. If the workspace already exists, adds the
        application group reference.

    .PARAMETER Config
        The merged configuration object with workspace settings.

    .PARAMETER ApplicationGroupId
        The ARM resource ID of the application group to associate.

    .EXAMPLE
        $result = New-AVDWorkspace -Config $config -ApplicationGroupId $appGroup.Id

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ApplicationGroupId
    )

    $workspaceName = $Config.workspace.name
    $resourceGroupName = $Config.hostPool.resourceGroupName

    if ($PSCmdlet.ShouldProcess($workspaceName, 'Create Workspace')) {
        try {
            $existing = Get-AzWvdWorkspace -ResourceGroupName $resourceGroupName -Name $workspaceName -ErrorAction SilentlyContinue

            if ($existing) {
                # Ensure app group is registered
                $appGroupRefs = $existing.ApplicationGroupReference
                if ($appGroupRefs -notcontains $ApplicationGroupId) {
                    $appGroupRefs += $ApplicationGroupId
                    Update-AzWvdWorkspace -ResourceGroupName $resourceGroupName -Name $workspaceName -ApplicationGroupReference $appGroupRefs -ErrorAction Stop | Out-Null
                }
                return [PSCustomObject]@{
                    StepName = 'Workspace'
                    Success  = $true
                    Message  = "Workspace '$workspaceName' already exists. Application group association verified."
                    Resource = $existing
                }
            }

            $splat = @{
                ResourceGroupName        = $resourceGroupName
                Name                     = $workspaceName
                Location                 = $Config.hostPool.location
                FriendlyName             = $Config.workspace.friendlyName
                ApplicationGroupReference = @($ApplicationGroupId)
                Tag                      = $Config.hostPool.tags
                ErrorAction              = 'Stop'
            }

            $workspace = New-AzWvdWorkspace @splat

            return [PSCustomObject]@{
                StepName = 'Workspace'
                Success  = $true
                Message  = "Workspace '$workspaceName' created."
                Resource = $workspace
            }
        } catch {
            return [PSCustomObject]@{
                StepName = 'Workspace'
                Success  = $false
                Message  = "Failed to create workspace '$workspaceName': $_"
                Resource = $null
            }
        }
    }
}

function New-AVDSessionHost {
    <#
    .SYNOPSIS
        Creates session host VMs with domain join for an AVD host pool.

    .DESCRIPTION
        Provisions the specified number of VMs as session hosts. Each VM is
        created with a NIC in the designated subnet, joined to the domain via
        the JsonADDomainExtension, and registered with the host pool using
        the registration token. Deploys in configurable batches for throttle
        safety.

    .PARAMETER Config
        The merged configuration object.

    .PARAMETER ImageReferenceId
        The full Azure resource ID of the image version to use.

    .PARAMETER RegistrationToken
        The host pool registration token for session host enrollment.

    .PARAMETER DomainJoinPassword
        The domain join account password as a SecureString.

    .PARAMETER BatchSize
        The number of VMs to deploy in parallel per batch. Defaults to 5.

    .EXAMPLE
        $results = New-AVDSessionHost -Config $config -ImageReferenceId $imageId -RegistrationToken $token -DomainJoinPassword $securePass

    .OUTPUTS
        System.Management.Automation.PSCustomObject[]
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageReferenceId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$RegistrationToken,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [securestring]$DomainJoinPassword,

        [Parameter()]
        [ValidateRange(1, 20)]
        [int]$BatchSize = 5
    )

    $results = [System.Collections.ArrayList]::new()
    $sessionHostCount = $Config.sessionHosts.count
    $namePrefix = $Config.sessionHosts.namePrefix
    $resourceGroupName = $Config.hostPool.resourceGroupName
    $location = $Config.hostPool.location

    # Resolve subnet ID
    $vnet = Get-AzVirtualNetwork -ResourceGroupName $Config.network.vnetResourceGroupName -Name $Config.network.vnetName -ErrorAction Stop
    $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $Config.network.subnetName }
    $subnetId = $subnet.Id

    # Build domain join credential
    $domainJoinUpn = $Config.domainJoin.domainJoinUserPrincipalName
    $domainJoinCredential = [PSCredential]::new($domainJoinUpn, $DomainJoinPassword)

    # Determine existing session host names to avoid conflicts
    $existingVms = Get-AzVM -ResourceGroupName $resourceGroupName -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like "$namePrefix*" } |
        ForEach-Object { $_.Name }

    $startIndex = 0
    if ($existingVms) {
        $existingIndices = $existingVms | ForEach-Object {
            $numPart = $_ -replace "^$([regex]::Escape($namePrefix))", ''
            if ($numPart -match '^\d+$') { [int]$numPart }
        } | Where-Object { $_ -ne $null }
        if ($existingIndices) {
            $startIndex = ($existingIndices | Measure-Object -Maximum).Maximum + 1
        }
    }

    $vmNames = @()
    for ($i = 0; $i -lt $sessionHostCount; $i++) {
        $vmNames += "$namePrefix$($startIndex + $i)"
    }

    # Deploy in batches
    $batches = [System.Collections.ArrayList]::new()
    for ($i = 0; $i -lt $vmNames.Count; $i += $BatchSize) {
        $batchEnd = [math]::Min($i + $BatchSize - 1, $vmNames.Count - 1)
        [void]$batches.Add($vmNames[$i..$batchEnd])
    }

    $totalVms = $vmNames.Count
    $currentVm = 0

    foreach ($batch in $batches) {
        $batchResults = $batch | ForEach-Object -ThrottleLimit $BatchSize -Parallel {
            $vmName = $_
            $cfgBlock = $using:Config
            $rgName = $using:resourceGroupName
            $loc = $using:location
            $snetId = $using:subnetId
            $imgRef = $using:ImageReferenceId
            $regToken = $using:RegistrationToken
            $djCred = $using:domainJoinCredential
            $djDomain = $using:Config.domainJoin.domainName
            $djOuPath = $using:Config.domainJoin.ouPath

            try {
                # Create NIC
                $nicName = "$vmName-nic"
                $ipConfig = New-AzNetworkInterfaceIpConfig -Name 'ipconfig1' -SubnetId $snetId -ErrorAction Stop
                $nic = New-AzNetworkInterface -Name $nicName -ResourceGroupName $rgName -Location $loc -IpConfiguration $ipConfig -Tag $cfgBlock.hostPool.tags -ErrorAction Stop

                # VM configuration
                $vmConfig = New-AzVMConfig -VMName $vmName -VMSize $cfgBlock.sessionHosts.vmSize -ErrorAction Stop

                if ($cfgBlock.sessionHosts.securityType -eq 'TrustedLaunch') {
                    $vmConfig = Set-AzVMSecurityProfile -VM $vmConfig -SecurityType 'TrustedLaunch' -ErrorAction Stop
                    $vmConfig = Set-AzVMUefi -VM $vmConfig -EnableSecureBoot $cfgBlock.sessionHosts.secureBootEnabled -EnableVtpm $cfgBlock.sessionHosts.vTpmEnabled -ErrorAction Stop
                }

                $vmConfig = Set-AzVMSourceImage -VM $vmConfig -Id $imgRef -ErrorAction Stop
                $vmConfig = Set-AzVMOSDisk -VM $vmConfig -CreateOption 'FromImage' -StorageAccountType $cfgBlock.sessionHosts.osDiskType -DiskSizeInGB $cfgBlock.sessionHosts.osDiskSizeGB -ErrorAction Stop
                $vmConfig = Add-AzVMNetworkInterface -VM $vmConfig -Id $nic.Id -ErrorAction Stop

                if ($cfgBlock.sessionHosts.licenseType) {
                    $vmConfig.LicenseType = $cfgBlock.sessionHosts.licenseType
                }

                # Create VM
                $vm = New-AzVM -ResourceGroupName $rgName -Location $loc -VM $vmConfig -Tag $cfgBlock.hostPool.tags -ErrorAction Stop

                # Domain join extension
                $djSettings = @{
                    Name    = $djDomain
                    OUPath  = $djOuPath
                    User    = $djCred.UserName
                    Restart = 'true'
                    Options = '3'  # NETSETUP_JOIN_DOMAIN + NETSETUP_ACCT_CREATE
                }
                $djProtectedSettings = @{
                    Password = $djCred.GetNetworkCredential().Password
                }

                Set-AzVMExtension -ResourceGroupName $rgName -VMName $vmName `
                    -Name 'JsonADDomainExtension' `
                    -Publisher 'Microsoft.Compute' `
                    -ExtensionType 'JsonADDomainExtension' `
                    -TypeHandlerVersion '1.3' `
                    -Settings $djSettings `
                    -ProtectedSettings $djProtectedSettings `
                    -Location $loc `
                    -ErrorAction Stop | Out-Null

                # AVD agent extension (register with host pool)
                $avdSettings = @{
                    RegistrationToken = $regToken
                }

                Set-AzVMExtension -ResourceGroupName $rgName -VMName $vmName `
                    -Name 'DSC' `
                    -Publisher 'Microsoft.Powershell' `
                    -ExtensionType 'DSC' `
                    -TypeHandlerVersion '2.77' `
                    -Settings @{
                        modulesUrl            = 'https://wvdportalstorageblob.blob.core.windows.net/galleryartifacts/Configuration_1.0.02714.342.zip'
                        configurationFunction = 'Configuration.ps1\AddSessionHost'
                        properties            = @{
                            hostPoolName          = $cfgBlock.hostPool.name
                            registrationInfoToken = $regToken
                        }
                    } `
                    -Location $loc `
                    -ErrorAction Stop | Out-Null

                [PSCustomObject]@{
                    StepName = "Session Host '$vmName'"
                    Success  = $true
                    Message  = "VM created, domain-joined, and registered with host pool."
                    VmName   = $vmName
                }
            } catch {
                [PSCustomObject]@{
                    StepName = "Session Host '$vmName'"
                    Success  = $false
                    Message  = "Failed: $_"
                    VmName   = $vmName
                }
            }
        }

        foreach ($batchResult in $batchResults) {
            $currentVm++
            [void]$results.Add($batchResult)
        }
    }

    return $results.ToArray()
}
