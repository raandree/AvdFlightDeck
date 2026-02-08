#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.Menu\AVDHostPool.Menu.psd1'
    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.Menu Module' {
    Context 'Show-AVDDeploymentSummary' {
        It 'Should accept a valid config object without error' {
            $config = [PSCustomObject]@{
                hostPool = [PSCustomObject]@{
                    name                  = 'hp-test-01'
                    resourceGroupName     = 'rg-test'
                    location              = 'westeurope'
                    type                  = 'Pooled'
                    loadBalancerType      = 'BreadthFirst'
                    maxSessionLimit       = 10
                    validationEnvironment = $false
                    friendlyName          = 'Test Pool'
                }
                sessionHosts = [PSCustomObject]@{
                    count       = 2
                    vmSize      = 'Standard_D4s_v5'
                    namePrefix  = 'vm-test-'
                    osDiskType  = 'Premium_LRS'
                    osDiskSizeGB = 128
                }
                network = [PSCustomObject]@{
                    vnetName   = 'vnet-test'
                    subnetName = 'snet-test'
                }
                domainJoin = [PSCustomObject]@{
                    domainName = 'test.local'
                    ouPath     = 'OU=Test'
                }
                monitoring = [PSCustomObject]@{
                    dataCollectionRuleId = '/subscriptions/sub/resourceGroups/rg/providers/Microsoft.Insights/dataCollectionRules/my-dcr'
                }
            }

            # Mock Read-Host to return 'N' (decline deployment)
            Mock Read-Host { return 'N' }

            $result = Show-AVDDeploymentSummary -Config $config -ImageVersion '1.0.0' -Category 'Internal'
            $result | Should -BeFalse
        }
    }

    Context 'Show-AVDProgressBar' {
        It 'Should not throw for valid parameters' {
            { Show-AVDProgressBar -Activity 'Testing' -CurrentStep 1 -TotalSteps 5 } | Should -Not -Throw
        }

        It 'Should not throw for completed progress' {
            { Show-AVDProgressBar -Activity 'Done' -CurrentStep 5 -TotalSteps 5 } | Should -Not -Throw
        }
    }

    Context 'Show-AVDCompletionSummary' {
        It 'Should display results without error' {
            $results = @(
                [PSCustomObject]@{ StepName = 'Step 1'; Success = $true; Message = 'OK' }
                [PSCustomObject]@{ StepName = 'Step 2'; Success = $false; Message = 'Failed' }
            )

            { Show-AVDCompletionSummary -Results $results -StartTime (Get-Date).AddMinutes(-5) -LogPath 'C:\test.log' } | Should -Not -Throw
        }
    }
}
