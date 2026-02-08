@{
    RootModule        = 'AVDHostPool.ImageResolver.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'd4e5f6a7-b8c9-0123-defa-234567890123'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Azure Compute Gallery image resolution for AVD Host Pool Deployer. Lists and selects image versions for session host deployment.'
    PowerShellVersion = '7.0'

    RequiredModules = @(
        'Az.Accounts'
        'Az.Compute'
    )

    FunctionsToExport = @(
        'Get-AVDImageVersion'
        'Get-AVDImageReference'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'ImageGallery', 'AzureVirtualDesktop')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
