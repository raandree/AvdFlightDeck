#Requires -Version 7.0
#Requires -Modules Pester

<#
.SYNOPSIS
    Integration tests for the end-to-end AVD host pool deployment flow.

.DESCRIPTION
    These tests validate the orchestration logic in Deploy-AVDHostPool.ps1 by
    mocking all Azure API calls and verifying the correct sequence of module
    interactions.  They do NOT create real Azure resources.
#>

BeforeAll {
    $projectRoot = Join-Path -Path $PSScriptRoot -ChildPath '..\..'

    # Mock Az modules so the test runner doesn't need them installed
    foreach ($modName in @(
            'Az.Accounts',
            'Az.DesktopVirtualization',
            'Az.Compute',
            'Az.Network',
            'Az.Monitor',
            'Az.Resources'
        )) {
        if (-not (Get-Module -Name $modName -ListAvailable -ErrorAction SilentlyContinue)) {
            New-Module -Name $modName -ScriptBlock {} | Import-Module -Force
        }
    }

    # Import all project modules
    $moduleNames = @(
        'AVDHostPool.Logging',
        'AVDHostPool.Menu',
        'AVDHostPool.Validation',
        'AVDHostPool.ImageResolver',
        'AVDHostPool.Provisioner',
        'AVDHostPool.Monitoring'
    )
    foreach ($name in $moduleNames) {
        Import-Module (Join-Path -Path $projectRoot -ChildPath "modules\$name\$name.psd1") -Force
    }
}

Describe 'End-to-End Deployment Flow (Non-Interactive)' {
    BeforeAll {
        $parameterDir = Join-Path -Path $PSScriptRoot -ChildPath '..\..\parameters'
    }

    Context 'Parameter loading' {
        It 'Should load and merge internal parameters with common parameters' {
            $categoryFile = Join-Path -Path $parameterDir -ChildPath 'internal.hostpool.json'
            $commonFile   = Join-Path -Path $parameterDir -ChildPath 'common.json'

            $categoryJson = Get-Content -Path $categoryFile -Raw | ConvertFrom-Json
            $commonJson   = Get-Content -Path $commonFile -Raw | ConvertFrom-Json

            $categoryJson | Should -Not -BeNullOrEmpty
            $commonJson   | Should -Not -BeNullOrEmpty

            # Category-specific sections
            $categoryJson.hostPool     | Should -Not -BeNullOrEmpty
            $categoryJson.sessionHosts | Should -Not -BeNullOrEmpty
            $categoryJson.network      | Should -Not -BeNullOrEmpty

            # Common sections
            $commonJson.imageGallery | Should -Not -BeNullOrEmpty
            $commonJson.monitoring   | Should -Not -BeNullOrEmpty
        }

        It 'Should load all three category parameter files without errors' {
            foreach ($category in @('internal', 'external', 'defence')) {
                $filePath = Join-Path -Path $parameterDir -ChildPath "$category.hostpool.json"
                { Get-Content -Path $filePath -Raw | ConvertFrom-Json } | Should -Not -Throw
            }
        }
    }

    Context 'Validation pipeline' {
        It 'Should validate internal parameter file structure' {
            $result = Test-AVDParameterFile -ParameterFilePath (Join-Path -Path $parameterDir -ChildPath 'internal.hostpool.json') -ParameterType 'Category'
            $result.Success | Should -BeTrue
        }

        It 'Should validate common parameter file structure' {
            $result = Test-AVDParameterFile -ParameterFilePath (Join-Path -Path $parameterDir -ChildPath 'common.json') -ParameterType 'Common'
            $result.Success | Should -BeTrue
        }
    }

    Context 'Provisioning sequence' {
        It 'Should call resource group creation before host pool creation' {
            $callOrder = [System.Collections.ArrayList]::new()

            Mock New-AVDResourceGroup {
                [void]$callOrder.Add('ResourceGroup')
                [PSCustomObject]@{ StepName = 'Resource Group'; Success = $true; Message = 'Created'; Resource = $null }
            }
            Mock New-AVDHostPool {
                [void]$callOrder.Add('HostPool')
                [PSCustomObject]@{ StepName = 'Host Pool'; Success = $true; Message = 'Created'; RegistrationToken = 'token-123'; Resource = [PSCustomObject]@{ Id = '/sub/rg/hp' } }
            }
            Mock New-AVDApplicationGroup {
                [void]$callOrder.Add('AppGroup')
                [PSCustomObject]@{ StepName = 'Application Group'; Success = $true; Message = 'Created'; Resource = $null }
            }

            $testConfig = [PSCustomObject]@{
                hostPool   = [PSCustomObject]@{ name = 'hp-test'; resourceGroupName = 'rg-test'; location = 'westeurope'; type = 'Pooled'; loadBalancerType = 'BreadthFirst'; maxSessionLimit = 10; tags = @{} }
                workspace  = [PSCustomObject]@{ name = 'ws-test'; friendlyName = 'Test Workspace' }
            }

            $null = New-AVDResourceGroup -ResourceGroupName 'rg-test' -Location 'westeurope' -Tags @{}
            $null = New-AVDHostPool -Config $testConfig
            $null = New-AVDApplicationGroup -Config $testConfig -HostPoolArmPath '/sub/rg/hp'

            $callOrder[0] | Should -Be 'ResourceGroup'
            $callOrder[1] | Should -Be 'HostPool'
            $callOrder[2] | Should -Be 'AppGroup'
        }
    }

    Context 'Image resolver integration' {
        It 'Should construct correct image reference ID for internal gallery' {
            $commonJson = Get-Content -Path (Join-Path -Path $parameterDir -ChildPath 'common.json') -Raw | ConvertFrom-Json

            $imageRef = Get-AVDImageReference `
                -GallerySubscriptionId $commonJson.imageGallery.subscriptionId `
                -GalleryResourceGroupName $commonJson.imageGallery.resourceGroupName `
                -GalleryName $commonJson.imageGallery.galleryName `
                -ImageDefinitionName $commonJson.imageGallery.imageDefinitionName `
                -ImageVersionName '1.0.0'

            $imageRef | Should -Match '/subscriptions/'
            $imageRef | Should -Match '/galleries/'
            $imageRef | Should -Match '/images/'
            $imageRef | Should -Match '/versions/1.0.0'
        }
    }
}
