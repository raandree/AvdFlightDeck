@{
    RootModule        = 'AVDHostPool.Logging.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Logging infrastructure for AVD Host Pool Deployer. Provides structured file and console logging with colour-coded status output.'
    PowerShellVersion = '7.0'

    FunctionsToExport = @(
        'Initialize-AVDLog'
        'Write-AVDLog'
        'Write-AVDBanner'
        'Write-AVDStatus'
        'Write-AVDSection'
        'Get-AVDLogPath'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'Logging', 'AzureVirtualDesktop')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
