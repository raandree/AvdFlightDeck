@{
    RootModule        = 'AVDHostPool.Menu.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'b2c3d4e5-f6a7-8901-bcde-f12345678901'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Interactive console menu system for AVD Host Pool Deployer. Provides colour-coded menus, progress bars, and deployment summaries.'
    PowerShellVersion = '7.0'

    FunctionsToExport = @(
        'Show-AVDMainMenu'
        'Show-AVDImageVersionMenu'
        'Show-AVDDeploymentSummary'
        'Show-AVDProgressBar'
        'Show-AVDCompletionSummary'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'Menu', 'Interactive', 'AzureVirtualDesktop')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
