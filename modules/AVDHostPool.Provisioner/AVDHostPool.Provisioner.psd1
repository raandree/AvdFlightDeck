@{
    RootModule        = 'AVDHostPool.Provisioner.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'e5f6a7b8-c9d0-1234-efab-345678901234'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Core deployment engine for AVD Host Pool Deployer. Provisions host pools, application groups, workspaces, and domain-joined session hosts.'
    PowerShellVersion = '7.0'

    RequiredModules = @(
        'Az.Accounts'
        'Az.DesktopVirtualization'
        'Az.Compute'
        'Az.Network'
        'Az.Resources'
    )

    FunctionsToExport = @(
        'New-AVDResourceGroup'
        'New-AVDHostPool'
        'New-AVDApplicationGroup'
        'New-AVDWorkspace'
        'New-AVDSessionHost'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'Provisioner', 'AzureVirtualDesktop', 'HostPool')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
