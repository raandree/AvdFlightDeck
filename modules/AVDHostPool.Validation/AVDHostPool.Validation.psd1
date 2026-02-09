@{
    RootModule        = 'AVDHostPool.Validation.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'c3d4e5f6-a7b8-9012-cdef-123456789012'
    Author            = 'Infrastructure Team'
    CompanyName       = 'Contoso'
    Copyright         = '(c) 2026. All rights reserved.'
    Description       = 'Pre-flight validation for AVD Host Pool Deployer. Validates Azure connectivity, resource groups, networks, image galleries, and parameter files.'
    PowerShellVersion = '7.0'

    RequiredModules = @(
        'Az.Accounts'
        'Az.Network'
        'Az.Compute'
        'Az.Resources'
        'Az.KeyVault'
    )

    FunctionsToExport = @(
        'Test-AVDAzureConnection'
        'Test-AVDResourceGroup'
        'Test-AVDNetwork'
        'Test-AVDImageGallery'
        'Test-AVDKeyVault'
        'Test-AVDParameterFile'
        'Invoke-AVDPreFlightValidation'
    )

    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('AVD', 'Validation', 'AzureVirtualDesktop')
            ProjectUri = 'https://github.com/contoso/AVD-HostPool-Deployer'
        }
    }
}
