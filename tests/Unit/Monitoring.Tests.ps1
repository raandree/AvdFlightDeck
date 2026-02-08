#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.Monitoring\AVDHostPool.Monitoring.psd1'

    # Mock Az modules
    foreach ($modName in @('Az.Accounts', 'Az.Compute', 'Az.Monitor')) {
        if (-not (Get-Module -Name $modName -ListAvailable -ErrorAction SilentlyContinue)) {
            New-Module -Name $modName -ScriptBlock {} | Import-Module -Force
        }
    }

    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.Monitoring Module' {
    Context 'Install-AVDAMAExtension' {
        It 'Should return success when extension is already installed' {
            Mock Get-AzVMExtension {
                [PSCustomObject]@{
                    Name              = 'AzureMonitorWindowsAgent'
                    ProvisioningState = 'Succeeded'
                }
            }

            $result = Install-AVDAMAExtension -ResourceGroupName 'rg-test' -VmName 'vm-01' -Location 'westeurope'
            $result.Success | Should -BeTrue
            $result.Message | Should -Match 'already installed'
        }

        It 'Should install extension and return success' {
            Mock Get-AzVMExtension { return $null }
            Mock Set-AzVMExtension { return $null }

            $result = Install-AVDAMAExtension -ResourceGroupName 'rg-test' -VmName 'vm-02' -Location 'westeurope'
            $result.Success | Should -BeTrue
        }

        It 'Should return failure after all retries are exhausted' {
            Mock Get-AzVMExtension { return $null }
            Mock Set-AzVMExtension { throw 'API Error' }
            Mock Start-Sleep {}

            $result = Install-AVDAMAExtension -ResourceGroupName 'rg-test' -VmName 'vm-fail' -Location 'westeurope' -RetryCount 2 -RetryDelaySeconds 5
            $result.Success | Should -BeFalse
            $result.Message | Should -Match 'Failed'
        }
    }

    Context 'New-AVDDataCollectionRuleAssociation' {
        It 'Should create DCR association successfully' {
            Mock Get-AzVM {
                [PSCustomObject]@{
                    Id   = '/subscriptions/sub/resourceGroups/rg/providers/Microsoft.Compute/virtualMachines/vm-01'
                    Name = 'vm-01'
                }
            }
            Mock New-AzDataCollectionRuleAssociation { return $null }

            $result = New-AVDDataCollectionRuleAssociation -ResourceGroupName 'rg-test' -VmName 'vm-01' -DataCollectionRuleId '/subscriptions/sub/resourceGroups/rg/providers/Microsoft.Insights/dataCollectionRules/dcr-01' -Confirm:$false
            $result.Success | Should -BeTrue
        }
    }

    Context 'Install-AVDMonitoringAgent' {
        It 'Should skip DCR association when AMA installation fails' {
            Mock Get-AzVMExtension { return $null }
            Mock Set-AzVMExtension { throw 'Install failed' }
            Mock Start-Sleep {}

            $results = Install-AVDMonitoringAgent `
                -ResourceGroupName 'rg-test' `
                -VmNames @('vm-fail') `
                -Location 'westeurope' `
                -DataCollectionRuleId '/subscriptions/sub/resourceGroups/rg/providers/dcr' `
                -RetryCount 1 `
                -RetryDelaySeconds 5 `
                -Confirm:$false

            $amaResult = $results | Where-Object { $_.StepName -match 'AMA' }
            $dcrResult = $results | Where-Object { $_.StepName -match 'DCR' }

            $amaResult.Success | Should -BeFalse
            $dcrResult.Success | Should -BeFalse
            $dcrResult.Message | Should -Match 'Skipped'
        }
    }
}
