#Requires -Version 7.0

Set-StrictMode -Version Latest

function Show-AVDMainMenu {
    <#
    .SYNOPSIS
        Displays the main deployment menu and returns the user's selection.

    .DESCRIPTION
        Presents an interactive console menu for selecting the AVD host pool
        category to deploy. Returns the selected category name or $null if the
        user chooses to quit.

    .EXAMPLE
        $category = Show-AVDMainMenu

        Displays the main menu and captures the selected category.

    .OUTPUTS
        System.String

        The selected category name (Internal, External, Defence) or $null.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $menuItems = @(
        @{ Key = '1'; Label = 'Internal Host Pool';  Description = 'Corporate employees, internal LOB apps';        Value = 'Internal'; Color = [System.ConsoleColor]::Green }
        @{ Key = '2'; Label = 'External Host Pool';  Description = 'External contractors, partners, vendors';       Value = 'External'; Color = [System.ConsoleColor]::Yellow }
        @{ Key = '3'; Label = 'Defence Host Pool';   Description = 'High-security, classified workloads';           Value = 'Defence';  Color = [System.ConsoleColor]::Red }
    )

    while ($true) {
        Write-Host ''
        Write-Host '  ╔══════════════════════════════════════════════════════╗' -ForegroundColor Cyan
        Write-Host '  ║     AVD Host Pool Deployment Toolkit                ║' -ForegroundColor Cyan
        Write-Host '  ║     Select Deployment Category                      ║' -ForegroundColor Cyan
        Write-Host '  ╚══════════════════════════════════════════════════════╝' -ForegroundColor Cyan
        Write-Host ''

        foreach ($item in $menuItems) {
            Write-Host "    [" -NoNewline
            Write-Host $item.Key -ForegroundColor $item.Color -NoNewline
            Write-Host "] " -NoNewline
            Write-Host $item.Label -ForegroundColor White -NoNewline
            Write-Host " - $($item.Description)" -ForegroundColor DarkGray
        }

        Write-Host ''
        Write-Host '    [' -NoNewline
        Write-Host 'Q' -ForegroundColor DarkRed -NoNewline
        Write-Host '] Quit' -ForegroundColor DarkGray
        Write-Host ''

        $selection = Read-Host '  Select an option'

        if ($selection -eq 'Q' -or $selection -eq 'q') {
            return $null
        }

        $match = $menuItems | Where-Object { $_.Key -eq $selection }
        if ($match) {
            return $match.Value
        }

        Write-Host '  Invalid selection. Please try again.' -ForegroundColor Red
    }
}

function Show-AVDImageVersionMenu {
    <#
    .SYNOPSIS
        Displays available image versions and returns the user's selection.

    .DESCRIPTION
        Presents a numbered list of available image versions from the Azure
        Compute Gallery. The user selects a version by number. Supports
        displaying version details including date and status.

    .PARAMETER ImageVersions
        An array of image version objects with Name, Date, and ProvisioningState
        properties.

    .EXAMPLE
        $selected = Show-AVDImageVersionMenu -ImageVersions $versions

        Displays image versions and returns the selected version object.

    .OUTPUTS
        System.Management.Automation.PSCustomObject

        The selected image version object.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [object[]]$ImageVersions
    )

    while ($true) {
        Write-Host ''
        Write-Host '  ╔══════════════════════════════════════════════════════╗' -ForegroundColor Magenta
        Write-Host '  ║     Select Image Version                            ║' -ForegroundColor Magenta
        Write-Host '  ╚══════════════════════════════════════════════════════╝' -ForegroundColor Magenta
        Write-Host ''

        Write-Host '    #   Version              Date                 Status' -ForegroundColor White
        Write-Host '    --- -------------------- -------------------- ----------' -ForegroundColor DarkGray

        for ($i = 0; $i -lt $ImageVersions.Count; $i++) {
            $version = $ImageVersions[$i]
            $num = ($i + 1).ToString().PadRight(3)
            $versionName = $version.Name.PadRight(20)
            $date = if ($version.Date) { $version.Date.ToString('yyyy-MM-dd HH:mm').PadRight(20) } else { 'N/A'.PadRight(20) }
            $state = if ($version.ProvisioningState) { $version.ProvisioningState } else { 'Unknown' }

            $stateColor = switch ($state) {
                'Succeeded' { [System.ConsoleColor]::Green }
                'Failed'    { [System.ConsoleColor]::Red }
                default     { [System.ConsoleColor]::Yellow }
            }

            Write-Host "    $num " -NoNewline
            Write-Host $versionName -ForegroundColor White -NoNewline
            Write-Host $date -ForegroundColor DarkGray -NoNewline
            Write-Host $state -ForegroundColor $stateColor
        }

        Write-Host ''
        $selection = Read-Host '  Enter version number (or Q to cancel)'

        if ($selection -eq 'Q' -or $selection -eq 'q') {
            return $null
        }

        $index = 0
        if ([int]::TryParse($selection, [ref]$index) -and $index -ge 1 -and $index -le $ImageVersions.Count) {
            return $ImageVersions[$index - 1]
        }

        Write-Host '  Invalid selection. Please try again.' -ForegroundColor Red
    }
}

function Show-AVDDeploymentSummary {
    <#
    .SYNOPSIS
        Displays a deployment summary and asks for confirmation.

    .DESCRIPTION
        Renders a detailed summary of the planned deployment including host pool
        settings, session host configuration, network details, and monitoring
        settings. Returns $true if the user confirms, $false otherwise.

    .PARAMETER Config
        The merged configuration object containing all deployment parameters.

    .PARAMETER ImageVersion
        The selected image version name.

    .PARAMETER Category
        The host pool category (Internal, External, Defence).

    .EXAMPLE
        $confirmed = Show-AVDDeploymentSummary -Config $config -ImageVersion '1.0.0' -Category 'Internal'

        Displays summary and returns confirmation status.

    .OUTPUTS
        System.Boolean
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Config,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageVersion,

        [Parameter(Mandatory)]
        [ValidateSet('Internal', 'External', 'Defence')]
        [string]$Category
    )

    $categoryColor = switch ($Category) {
        'Internal' { [System.ConsoleColor]::Green }
        'External' { [System.ConsoleColor]::Yellow }
        'Defence'  { [System.ConsoleColor]::Red }
    }

    Write-Host ''
    Write-Host '  ╔══════════════════════════════════════════════════════╗' -ForegroundColor $categoryColor
    Write-Host '  ║     Deployment Summary                              ║' -ForegroundColor $categoryColor
    Write-Host '  ╚══════════════════════════════════════════════════════╝' -ForegroundColor $categoryColor
    Write-Host ''

    $summaryItems = @(
        @{ Label = 'Category';           Value = $Category }
        @{ Label = 'Host Pool';          Value = $Config.hostPool.name }
        @{ Label = 'Resource Group';     Value = $Config.hostPool.resourceGroupName }
        @{ Label = 'Location';           Value = $Config.hostPool.location }
        @{ Label = 'Pool Type';          Value = $Config.hostPool.type }
        @{ Label = 'Load Balancer';      Value = $Config.hostPool.loadBalancerType }
        @{ Label = 'Max Sessions';       Value = $Config.hostPool.maxSessionLimit }
        @{ Label = 'Validation Env';     Value = $Config.hostPool.validationEnvironment }
        @{ Label = ''; Value = '' }
        @{ Label = 'Session Hosts';      Value = $Config.sessionHosts.count }
        @{ Label = 'VM Size';            Value = $Config.sessionHosts.vmSize }
        @{ Label = 'Name Prefix';        Value = $Config.sessionHosts.namePrefix }
        @{ Label = 'OS Disk';            Value = "$($Config.sessionHosts.osDiskType) ($($Config.sessionHosts.osDiskSizeGB) GB)" }
        @{ Label = 'Image Version';      Value = $ImageVersion }
        @{ Label = ''; Value = '' }
        @{ Label = 'VNet';               Value = "$($Config.network.vnetName) / $($Config.network.subnetName)" }
        @{ Label = 'Domain';             Value = $Config.domainJoin.domainName }
        @{ Label = 'OU Path';            Value = $Config.domainJoin.ouPath }
        @{ Label = ''; Value = '' }
        @{ Label = 'Monitoring';         Value = 'Azure Monitoring Agent (AMA)' }
        @{ Label = 'DCR';                Value = $Config.monitoring.dataCollectionRuleId.Split('/')[-1] }
    )

    foreach ($item in $summaryItems) {
        if ($item.Label -eq '') {
            Write-Host ''
            continue
        }
        $labelPadded = $item.Label.PadRight(20)
        Write-Host "    $labelPadded" -ForegroundColor DarkGray -NoNewline
        Write-Host $item.Value -ForegroundColor White
    }

    Write-Host ''
    Write-Host '  ────────────────────────────────────────────────────' -ForegroundColor DarkGray
    $confirmation = Read-Host '  Proceed with deployment? (Y/N)'

    return ($confirmation -eq 'Y' -or $confirmation -eq 'y')
}

function Show-AVDProgressBar {
    <#
    .SYNOPSIS
        Displays a text-based progress bar in the console.

    .DESCRIPTION
        Renders a visual progress bar showing the current step within a total
        number of steps, with a descriptive activity label.

    .PARAMETER Activity
        The label describing the current activity.

    .PARAMETER CurrentStep
        The current step number (1-based).

    .PARAMETER TotalSteps
        The total number of steps.

    .EXAMPLE
        Show-AVDProgressBar -Activity 'Creating VM 3' -CurrentStep 3 -TotalSteps 5

        Displays a progress bar at 60% completion.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Activity,

        [Parameter(Mandatory)]
        [ValidateRange(0, 1000)]
        [int]$CurrentStep,

        [Parameter(Mandatory)]
        [ValidateRange(1, 1000)]
        [int]$TotalSteps
    )

    $percentComplete = [math]::Round(($CurrentStep / $TotalSteps) * 100)
    $barLength = 30
    $filledLength = [math]::Round(($percentComplete / 100) * $barLength)
    $emptyLength = $barLength - $filledLength

    $filled = '█' * $filledLength
    $empty = '░' * $emptyLength

    Write-Host "`r  [$filled$empty] $percentComplete% - $Activity    " -NoNewline -ForegroundColor Cyan

    if ($CurrentStep -eq $TotalSteps) {
        Write-Host ''
    }
}

function Show-AVDCompletionSummary {
    <#
    .SYNOPSIS
        Displays a deployment completion summary with results.

    .DESCRIPTION
        Renders a final summary showing which deployment steps succeeded or
        failed, including timing information and the log file location.

    .PARAMETER Results
        An array of result objects with StepName, Success, and Message properties.

    .PARAMETER StartTime
        The deployment start time for calculating elapsed duration.

    .PARAMETER LogPath
        The path to the deployment log file.

    .EXAMPLE
        Show-AVDCompletionSummary -Results $results -StartTime $start -LogPath $logPath

        Displays the final deployment summary.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory)]
        [object[]]$Results,

        [Parameter(Mandatory)]
        [datetime]$StartTime,

        [Parameter()]
        [string]$LogPath
    )

    $elapsed = (Get-Date) - $StartTime
    $successCount = ($Results | Where-Object { $_.Success }).Count
    $failCount = ($Results | Where-Object { -not $_.Success }).Count

    $overallColor = if ($failCount -eq 0) { [System.ConsoleColor]::Green } else { [System.ConsoleColor]::Red }

    Write-Host ''
    Write-Host '  ╔══════════════════════════════════════════════════════╗' -ForegroundColor $overallColor
    Write-Host '  ║     Deployment Complete                             ║' -ForegroundColor $overallColor
    Write-Host '  ╚══════════════════════════════════════════════════════╝' -ForegroundColor $overallColor
    Write-Host ''

    foreach ($result in $Results) {
        $icon = if ($result.Success) { '[OK]' } else { '[FAIL]' }
        $color = if ($result.Success) { [System.ConsoleColor]::Green } else { [System.ConsoleColor]::Red }

        Write-Host "    $icon " -ForegroundColor $color -NoNewline
        Write-Host "$($result.StepName): " -ForegroundColor White -NoNewline
        Write-Host $result.Message -ForegroundColor DarkGray
    }

    Write-Host ''
    Write-Host "    Succeeded: $successCount  |  Failed: $failCount  |  Duration: $($elapsed.ToString('hh\:mm\:ss'))" -ForegroundColor $overallColor
    if ($LogPath) {
        Write-Host "    Log file:  $LogPath" -ForegroundColor DarkGray
    }
    Write-Host ''
}
