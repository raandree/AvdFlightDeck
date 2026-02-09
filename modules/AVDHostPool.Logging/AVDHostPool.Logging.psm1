#Requires -Version 7.0

Set-StrictMode -Version Latest

# Module-scoped state
$script:LogFilePath = $null
$script:LogLevel = 'Information'

function Initialize-AVDLog {
    <#
    .SYNOPSIS
        Initializes the logging system with a timestamped log file.

    .DESCRIPTION
        Creates a new log file in the specified directory with a timestamp in the
        filename. Sets the module-scoped log file path and log level for all
        subsequent logging operations.

    .PARAMETER LogDirectory
        The directory where log files will be created. Defaults to a 'logs'
        folder relative to the script root.

    .PARAMETER Level
        The minimum log level to record. Messages below this level are discarded.
        Valid values: Debug, Information, Warning, Error.

    .EXAMPLE
        Initialize-AVDLog -LogDirectory 'C:\Logs' -Level 'Debug'

        Initializes logging to C:\Logs with debug-level verbosity.

    .OUTPUTS
        System.String

        Returns the full path to the created log file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$LogDirectory = (Join-Path -Path $PSScriptRoot -ChildPath '..\..\logs'),

        [Parameter()]
        [ValidateSet('Debug', 'Information', 'Warning', 'Error')]
        [string]$Level = 'Information'
    )

    $resolvedDirectory = [System.IO.Path]::GetFullPath($LogDirectory)

    if (-not (Test-Path -Path $resolvedDirectory)) {
        New-Item -Path $resolvedDirectory -ItemType Directory -Force | Out-Null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $script:LogFilePath = Join-Path -Path $resolvedDirectory -ChildPath "AVDDeploy_$timestamp.log"
    $script:LogLevel = $Level

    # Write header
    $header = @(
        "========================================"
        "  AVD Host Pool Deployment Log"
        "  Started: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        "  Log Level: $Level"
        "========================================"
    )
    $header | Out-File -FilePath $script:LogFilePath -Encoding utf8

    Write-Verbose "Log initialized at '$($script:LogFilePath)'"
    return $script:LogFilePath
}

function Write-AVDLog {
    <#
    .SYNOPSIS
        Writes a structured log entry to the log file and console.

    .DESCRIPTION
        Writes a timestamped, level-tagged message to both the active log file
        and the appropriate PowerShell output stream. Messages below the
        configured log level are discarded.

    .PARAMETER Message
        The log message to record.

    .PARAMETER Level
        The severity level of the message. Defaults to Information.

    .PARAMETER Component
        The name of the component or module emitting the log entry.

    .EXAMPLE
        Write-AVDLog -Message 'Deploying host pool' -Level 'Information' -Component 'Provisioner'

        Writes an informational log entry from the Provisioner component.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Debug', 'Information', 'Warning', 'Error')]
        [string]$Level = 'Information',

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Component = 'General',

        [Parameter()]
        [switch]$FileOnly
    )

    process {
        $levelOrder = @{ Debug = 0; Information = 1; Warning = 2; Error = 3 }

        if ($levelOrder[$Level] -lt $levelOrder[$script:LogLevel]) {
            return
        }

        $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'
        $logEntry = "[$timestamp] [$($Level.ToUpper().PadRight(11))] [$Component] $Message"

        # Write to file if initialized
        if ($script:LogFilePath -and (Test-Path -Path $script:LogFilePath)) {
            $logEntry | Out-File -FilePath $script:LogFilePath -Append -Encoding utf8
        }

        # Write to appropriate console stream (skip when caller already wrote to console)
        if (-not $FileOnly) {
            switch ($Level) {
                'Debug' { Write-Debug $Message }
                'Information' { Write-Information $Message -InformationAction Continue }
                'Warning' { Write-Warning $Message }
                'Error' { Write-Error $Message }
            }
        }
    }
}

function Write-AVDBanner {
    <#
    .SYNOPSIS
        Displays a styled banner in the console.

    .DESCRIPTION
        Renders a colour-coded banner with a title and optional subtitle for
        visual separation in the console output.

    .PARAMETER Title
        The main title text for the banner.

    .PARAMETER Subtitle
        An optional subtitle displayed below the title.

    .PARAMETER Color
        The foreground colour for the banner border. Defaults to Cyan.

    .EXAMPLE
        Write-AVDBanner -Title 'AVD Deployer' -Subtitle 'v1.0.0'

        Displays a cyan-bordered banner with the given title and subtitle.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Title,

        [Parameter()]
        [string]$Subtitle = '',

        [Parameter()]
        [System.ConsoleColor]$Color = [System.ConsoleColor]::Cyan
    )

    $width = 60
    $border = '=' * $width
    $padding = ' ' * (($width - $Title.Length - 2) / 2)

    Write-Host ''
    Write-Host $border -ForegroundColor $Color
    Write-Host "$padding $Title" -ForegroundColor $Color
    if ($Subtitle) {
        $subPadding = ' ' * (($width - $Subtitle.Length - 2) / 2)
        Write-Host "$subPadding $Subtitle" -ForegroundColor DarkGray
    }
    Write-Host $border -ForegroundColor $Color
    Write-Host ''
}

function Write-AVDStatus {
    <#
    .SYNOPSIS
        Displays a colour-coded status message in the console.

    .DESCRIPTION
        Writes a status message with an icon prefix and colour coding based on
        the status type. Also logs the message to the log file.

    .PARAMETER Message
        The status message to display.

    .PARAMETER Type
        The type of status: Success, Failure, Info, or Working.

    .PARAMETER Component
        The component name for log file attribution.

    .EXAMPLE
        Write-AVDStatus -Message 'Host pool created' -Type 'Success' -Component 'Provisioner'

        Displays a green checkmark status message.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Success', 'Failure', 'Info', 'Working')]
        [string]$Type = 'Info',

        [Parameter()]
        [string]$Component = 'General'
    )

    $iconMap = @{
        Success = @{ Icon = '[OK]'; Color = [System.ConsoleColor]::Green; Level = 'Information' }
        Failure = @{ Icon = '[FAIL]'; Color = [System.ConsoleColor]::Red; Level = 'Error' }
        Info    = @{ Icon = '[INFO]'; Color = [System.ConsoleColor]::Cyan; Level = 'Information' }
        Working = @{ Icon = '[....]'; Color = [System.ConsoleColor]::Yellow; Level = 'Information' }
    }

    $style = $iconMap[$Type]
    Write-Host "  $($style.Icon) " -ForegroundColor $style.Color -NoNewline
    Write-Host $Message

    Write-AVDLog -Message $Message -Level $style.Level -Component $Component -FileOnly
}

function Write-AVDSection {
    <#
    .SYNOPSIS
        Displays a section header in the console.

    .DESCRIPTION
        Renders a visually distinct section divider with a title to organize
        console output during deployment.

    .PARAMETER Title
        The section title.

    .EXAMPLE
        Write-AVDSection -Title 'Pre-flight Validation'

        Displays a section header for pre-flight validation.

    .OUTPUTS
        None
    #>
    [CmdletBinding()]
    [OutputType([void])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Title
    )

    Write-Host ''
    Write-Host "--- $Title ---" -ForegroundColor White
    Write-Host ''

    Write-AVDLog -Message "=== SECTION: $Title ===" -Level 'Information' -Component 'General' -FileOnly
}

function Get-AVDLogPath {
    <#
    .SYNOPSIS
        Returns the current log file path.

    .DESCRIPTION
        Returns the module-scoped log file path set during initialization.

    .EXAMPLE
        $logPath = Get-AVDLogPath

        Gets the current log file path.

    .OUTPUTS
        System.String
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return $script:LogFilePath
}
