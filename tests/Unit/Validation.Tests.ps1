#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.Validation\AVDHostPool.Validation.psd1'

    # Mock Az modules so the module can import without them installed
    foreach ($modName in @('Az.Accounts', 'Az.Network', 'Az.Compute', 'Az.Resources')) {
        if (-not (Get-Module -Name $modName -ListAvailable -ErrorAction SilentlyContinue)) {
            New-Module -Name $modName -ScriptBlock {} | Import-Module -Force
        }
    }

    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.Validation Module' {
    Context 'Test-AVDParameterFile' {
        It 'Should pass validation for a valid category parameter file' {
            $testFile = Join-Path -Path $TestDrive -ChildPath 'valid-category.json'

            $validConfig = @{
                hostPool = @{
                    name              = 'hp-test'
                    resourceGroupName = 'rg-test'
                    location          = 'westeurope'
                    type              = 'Pooled'
                    loadBalancerType  = 'BreadthFirst'
                    maxSessionLimit   = 10
                }
                sessionHosts = @{
                    count      = 2
                    vmSize     = 'Standard_D4s_v5'
                    namePrefix = 'vm-'
                    osDiskType = 'Premium_LRS'
                }
                network = @{
                    vnetResourceGroupName = 'rg-net'
                    vnetName              = 'vnet-test'
                    subnetName            = 'snet-test'
                }
                domainJoin = @{
                    domainName                 = 'test.local'
                    ouPath                     = 'OU=Test'
                    domainJoinUserPrincipalName = 'user@test.local'
                }
            }

            $validConfig | ConvertTo-Json -Depth 10 | Set-Content -Path $testFile

            $result = Test-AVDParameterFile -ParameterFilePath $testFile -ParameterType 'Category'
            $result.Success | Should -BeTrue
        }

        It 'Should fail validation when a required section is missing' {
            $testFile = Join-Path -Path $TestDrive -ChildPath 'missing-section.json'

            $invalidConfig = @{
                hostPool = @{
                    name              = 'hp-test'
                    resourceGroupName = 'rg-test'
                    location          = 'westeurope'
                    type              = 'Pooled'
                    loadBalancerType  = 'BreadthFirst'
                    maxSessionLimit   = 10
                }
                # sessionHosts section is missing
                network = @{
                    vnetResourceGroupName = 'rg-net'
                    vnetName              = 'vnet-test'
                    subnetName            = 'snet-test'
                }
                domainJoin = @{
                    domainName                 = 'test.local'
                    ouPath                     = 'OU=Test'
                    domainJoinUserPrincipalName = 'user@test.local'
                }
            }

            $invalidConfig | ConvertTo-Json -Depth 10 | Set-Content -Path $testFile

            $result = Test-AVDParameterFile -ParameterFilePath $testFile -ParameterType 'Category'
            $result.Success | Should -BeFalse
            $result.Message | Should -Match 'sessionHosts'
        }

        It 'Should fail validation when a required field is missing' {
            $testFile = Join-Path -Path $TestDrive -ChildPath 'missing-field.json'

            $invalidConfig = @{
                hostPool = @{
                    name = 'hp-test'
                    # resourceGroupName is missing
                    location         = 'westeurope'
                    type             = 'Pooled'
                    loadBalancerType = 'BreadthFirst'
                    maxSessionLimit  = 10
                }
                sessionHosts = @{
                    count      = 2
                    vmSize     = 'Standard_D4s_v5'
                    namePrefix = 'vm-'
                    osDiskType = 'Premium_LRS'
                }
                network = @{
                    vnetResourceGroupName = 'rg-net'
                    vnetName              = 'vnet-test'
                    subnetName            = 'snet-test'
                }
                domainJoin = @{
                    domainName                 = 'test.local'
                    ouPath                     = 'OU=Test'
                    domainJoinUserPrincipalName = 'user@test.local'
                }
            }

            $invalidConfig | ConvertTo-Json -Depth 10 | Set-Content -Path $testFile

            $result = Test-AVDParameterFile -ParameterFilePath $testFile -ParameterType 'Category'
            $result.Success | Should -BeFalse
            $result.Message | Should -Match 'resourceGroupName'
        }

        It 'Should pass validation for a valid common parameter file' {
            $testFile = Join-Path -Path $TestDrive -ChildPath 'valid-common.json'

            $validCommon = @{
                imageGallery = @{
                    subscriptionId      = 'sub-123'
                    resourceGroupName   = 'rg-gallery'
                    galleryName         = 'gal_images'
                    imageDefinitionName = 'win11-avd'
                }
                monitoring = @{
                    logAnalyticsWorkspaceId = '/subscriptions/sub/resourceGroups/rg/providers/...'
                    dataCollectionRuleId    = '/subscriptions/sub/resourceGroups/rg/providers/...'
                }
            }

            $validCommon | ConvertTo-Json -Depth 10 | Set-Content -Path $testFile

            $result = Test-AVDParameterFile -ParameterFilePath $testFile -ParameterType 'Common'
            $result.Success | Should -BeTrue
        }

        It 'Should fail for invalid JSON content' {
            $testFile = Join-Path -Path $TestDrive -ChildPath 'invalid.json'
            'not valid json {{{' | Set-Content -Path $testFile

            $result = Test-AVDParameterFile -ParameterFilePath $testFile -ParameterType 'Category'
            $result.Success | Should -BeFalse
            $result.Message | Should -Match 'Failed to parse'
        }
    }

    Context 'Test-AVDAzureConnection' {
        It 'Should return failure when no Azure context exists' {
            Mock Get-AzContext { return $null }
            Mock Connect-AzAccount {}

            $result = Test-AVDAzureConnection
            $result.Success | Should -BeFalse
        }
    }
}
