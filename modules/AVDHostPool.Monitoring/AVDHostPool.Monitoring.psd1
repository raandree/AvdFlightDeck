@{
    RootModule        = 'AVDHostPool.Monitoring.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'f6a7b8c9-d0e1-2345-fabc-456789012345'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Azure Monitoring Agent deployment for AVD Host Pool Deployer. Installs AMA extension and associates Data Collection Rules.'
    PowerShellVersion = '7.0'

    RequiredModules = @(
        'Az.Accounts'
        'Az.Compute'
        'Az.Monitor'
    )

    FunctionsToExport = @(
        'Install-AVDMonitoringAgent'
        'Install-AVDAMAExtension'
        'New-AVDDataCollectionRuleAssociation'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'Monitoring', 'AMA', 'AzureVirtualDesktop')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
