#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.Provisioner\AVDHostPool.Provisioner.psd1'

    # Mock Az modules
    foreach ($modName in @('Az.Accounts', 'Az.DesktopVirtualization', 'Az.Compute', 'Az.Network', 'Az.Resources')) {
        if (-not (Get-Module -Name $modName -ListAvailable -ErrorAction SilentlyContinue)) {
            New-Module -Name $modName -ScriptBlock {} | Import-Module -Force
        }
    }

    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.Provisioner Module' {
    Context 'New-AVDResourceGroup' {
        It 'Should return success when resource group already exists' {
            Mock Get-AzResourceGroup {
                [PSCustomObject]@{
                    ResourceGroupName = 'rg-test'
                    Location          = 'westeurope'
                }
            }

            $result = New-AVDResourceGroup -ResourceGroupName 'rg-test' -Location 'westeurope'
            $result.Success | Should -BeTrue
            $result.Message | Should -Match 'already exists'
        }

        It 'Should create a new resource group when it does not exist' {
            Mock Get-AzResourceGroup { return $null }
            Mock New-AzResourceGroup {
                [PSCustomObject]@{
                    ResourceGroupName = 'rg-new'
                    Location          = 'westeurope'
                }
            }

            $result = New-AVDResourceGroup -ResourceGroupName 'rg-new' -Location 'westeurope' -Tags @{ Test = 'true' }
            $result.Success | Should -BeTrue
            $result.Message | Should -Match 'created'
        }

        It 'Should return failure when creation throws' {
            Mock Get-AzResourceGroup { return $null }
            Mock New-AzResourceGroup { throw 'Access denied' }

            $result = New-AVDResourceGroup -ResourceGroupName 'rg-fail' -Location 'westeurope'
            $result.Success | Should -BeFalse
            $result.Message | Should -Match 'Failed'
        }
    }

    Context 'New-AVDHostPool' {
        It 'Should regenerate token when host pool already exists' {
            $config = [PSCustomObject]@{
                hostPool = [PSCustomObject]@{
                    name                  = 'hp-existing'
                    resourceGroupName     = 'rg-test'
                    location              = 'westeurope'
                    type                  = 'Pooled'
                    loadBalancerType      = 'BreadthFirst'
                    maxSessionLimit       = 10
                    preferredAppGroupType = 'Desktop'
                    validationEnvironment = $false
                    startVMOnConnect      = $true
                    friendlyName          = 'Existing Pool'
                    description           = 'Test'
                    tags                  = @{ Env = 'Test' }
                }
            }

            Mock Get-AzWvdHostPool {
                [PSCustomObject]@{ Name = 'hp-existing'; Id = '/subscriptions/sub/resourceGroups/rg/providers/Microsoft.DesktopVirtualization/hostPools/hp-existing' }
            }
            Mock New-AzWvdRegistrationInfo {
                [PSCustomObject]@{ Token = 'mock-token-123' }
            }

            $result = New-AVDHostPool -Config $config
            $result.Success | Should -BeTrue
            $result.RegistrationToken | Should -Be 'mock-token-123'
            $result.Message | Should -Match 'already exists'
        }
    }
}
