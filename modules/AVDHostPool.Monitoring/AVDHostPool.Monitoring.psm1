#Requires -Version 7.0
#Requires -Modules Az.Accounts, Az.Compute, Az.Monitor

Set-StrictMode -Version Latest

function Install-AVDMonitoringAgent {
    <#
    .SYNOPSIS
        Installs the Azure Monitoring Agent on session host VMs.

    .DESCRIPTION
        Deploys the AzureMonitorWindowsAgent VM extension to each specified VM
        and associates a Data Collection Rule. Processes VMs sequentially with
        retry logic for transient failures.

    .PARAMETER ResourceGroupName
        The resource group containing the VMs.

    .PARAMETER VmNames
        An array of VM names to install the agent on.

    .PARAMETER Location
        The Azure region of the VMs.

    .PARAMETER DataCollectionRuleId
        The ARM resource ID of the Data Collection Rule to associate.

    .PARAMETER RetryCount
        Number of retry attempts for transient failures. Defaults to 3.

    .PARAMETER RetryDelaySeconds
        Delay in seconds between retries. Defaults to 30.

    .EXAMPLE
        $results = Install-AVDMonitoringAgent -ResourceGroupName 'rg-avd' -VmNames @('vm-01', 'vm-02') -Location 'westeurope' -DataCollectionRuleId '/subscriptions/.../dcr'

    .OUTPUTS
        System.Management.Automation.PSCustomObject[]
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$VmNames,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Location,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$DataCollectionRuleId,

        [Parameter()]
        [ValidateRange(1, 10)]
        [int]$RetryCount = 3,

        [Parameter()]
        [ValidateRange(5, 300)]
        [int]$RetryDelaySeconds = 30
    )

    $results = [System.Collections.ArrayList]::new()

    foreach ($vmName in $VmNames) {
        if ($PSCmdlet.ShouldProcess($vmName, 'Install Azure Monitoring Agent')) {
            $amaResult = Install-AVDAMAExtension -ResourceGroupName $ResourceGroupName -VmName $vmName -Location $Location -RetryCount $RetryCount -RetryDelaySeconds $RetryDelaySeconds

            [void]$results.Add($amaResult)

            if ($amaResult.Success) {
                $dcrResult = New-AVDDataCollectionRuleAssociation -ResourceGroupName $ResourceGroupName -VmName $vmName -DataCollectionRuleId $DataCollectionRuleId -RetryCount $RetryCount -RetryDelaySeconds $RetryDelaySeconds

                [void]$results.Add($dcrResult)
            } else {
                [void]$results.Add([PSCustomObject]@{
                    StepName = "DCR Association '$vmName'"
                    Success  = $false
                    Message  = "Skipped — AMA installation failed for '$vmName'."
                })
            }
        }
    }

    return $results.ToArray()
}

function Install-AVDAMAExtension {
    <#
    .SYNOPSIS
        Installs the AzureMonitorWindowsAgent VM extension on a single VM.

    .DESCRIPTION
        Deploys the AzureMonitorWindowsAgent extension with retry logic for
        transient Azure API failures. Uses exponential backoff between retries.

    .PARAMETER ResourceGroupName
        The resource group containing the VM.

    .PARAMETER VmName
        The name of the VM.

    .PARAMETER Location
        The Azure region of the VM.

    .PARAMETER RetryCount
        Number of retry attempts. Defaults to 3.

    .PARAMETER RetryDelaySeconds
        Base delay in seconds between retries. Defaults to 30.

    .EXAMPLE
        $result = Install-AVDAMAExtension -ResourceGroupName 'rg-avd' -VmName 'vm-01' -Location 'westeurope'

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
        [string]$VmName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Location,

        [Parameter()]
        [int]$RetryCount = 3,

        [Parameter()]
        [int]$RetryDelaySeconds = 30
    )

    # Check if extension already installed
    $existingExtension = Get-AzVMExtension -ResourceGroupName $ResourceGroupName -VMName $VmName -Name 'AzureMonitorWindowsAgent' -ErrorAction SilentlyContinue

    if ($existingExtension -and $existingExtension.ProvisioningState -eq 'Succeeded') {
        return [PSCustomObject]@{
            StepName = "AMA Extension '$VmName'"
            Success  = $true
            Message  = "AMA extension already installed on '$VmName'."
        }
    }

    for ($attempt = 1; $attempt -le $RetryCount; $attempt++) {
        try {
            $splat = @{
                ResourceGroupName  = $ResourceGroupName
                VMName             = $VmName
                Name               = 'AzureMonitorWindowsAgent'
                Publisher          = 'Microsoft.Azure.Monitor'
                ExtensionType      = 'AzureMonitorWindowsAgent'
                TypeHandlerVersion = '1.0'
                Location           = $Location
                EnableAutomaticUpgrade = $true
                ErrorAction        = 'Stop'
            }

            Set-AzVMExtension @splat | Out-Null

            return [PSCustomObject]@{
                StepName = "AMA Extension '$VmName'"
                Success  = $true
                Message  = "AMA extension installed on '$VmName' (attempt $attempt)."
            }
        } catch {
            Write-Warning "AMA install attempt $attempt of $RetryCount failed for '$VmName': $_"

            if ($attempt -lt $RetryCount) {
                $delay = $RetryDelaySeconds * [math]::Pow(2, $attempt - 1)
                Write-Verbose "Retrying in $delay seconds..."
                Start-Sleep -Seconds $delay
            }
        }
    }

    return [PSCustomObject]@{
        StepName = "AMA Extension '$VmName'"
        Success  = $false
        Message  = "Failed to install AMA on '$VmName' after $RetryCount attempts."
    }
}

function New-AVDDataCollectionRuleAssociation {
    <#
    .SYNOPSIS
        Associates a Data Collection Rule with a VM.

    .DESCRIPTION
        Creates a DCR association linking the specified Data Collection Rule
        to a VM for Azure Monitor data routing. Includes retry logic.

    .PARAMETER ResourceGroupName
        The resource group containing the VM.

    .PARAMETER VmName
        The name of the VM.

    .PARAMETER DataCollectionRuleId
        The ARM resource ID of the Data Collection Rule.

    .PARAMETER RetryCount
        Number of retry attempts. Defaults to 3.

    .PARAMETER RetryDelaySeconds
        Base delay in seconds between retries. Defaults to 30.

    .EXAMPLE
        $result = New-AVDDataCollectionRuleAssociation -ResourceGroupName 'rg-avd' -VmName 'vm-01' -DataCollectionRuleId $dcrId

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
        [string]$VmName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$DataCollectionRuleId,

        [Parameter()]
        [int]$RetryCount = 3,

        [Parameter()]
        [int]$RetryDelaySeconds = 30
    )

    if ($PSCmdlet.ShouldProcess($VmName, 'Associate Data Collection Rule')) {
        $vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VmName -ErrorAction Stop
        $associationName = "dcr-assoc-$VmName"

        for ($attempt = 1; $attempt -le $RetryCount; $attempt++) {
            try {
                $splat = @{
                    TargetResourceId      = $vm.Id
                    AssociationName       = $associationName
                    RuleId                = $DataCollectionRuleId
                    ErrorAction           = 'Stop'
                }

                New-AzDataCollectionRuleAssociation @splat | Out-Null

                return [PSCustomObject]@{
                    StepName = "DCR Association '$VmName'"
                    Success  = $true
                    Message  = "Data Collection Rule associated with '$VmName' (attempt $attempt)."
                }
            } catch {
                Write-Warning "DCR association attempt $attempt of $RetryCount failed for '$VmName': $_"

                if ($attempt -lt $RetryCount) {
                    $delay = $RetryDelaySeconds * [math]::Pow(2, $attempt - 1)
                    Start-Sleep -Seconds $delay
                }
            }
        }

        return [PSCustomObject]@{
            StepName = "DCR Association '$VmName'"
            Success  = $false
            Message  = "Failed to associate DCR with '$VmName' after $RetryCount attempts."
        }
    }
}
