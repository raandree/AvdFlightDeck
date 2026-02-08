#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.ImageResolver\AVDHostPool.ImageResolver.psd1'

    # Mock Az modules
    foreach ($modName in @('Az.Accounts', 'Az.Compute')) {
        if (-not (Get-Module -Name $modName -ListAvailable -ErrorAction SilentlyContinue)) {
            New-Module -Name $modName -ScriptBlock {} | Import-Module -Force
        }
    }

    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.ImageResolver Module' {
    Context 'Get-AVDImageReference' {
        It 'Should construct a valid image reference ID' {
            $result = Get-AVDImageReference `
                -GallerySubscriptionId 'sub-123' `
                -GalleryResourceGroupName 'rg-gallery' `
                -GalleryName 'gal_images' `
                -ImageDefinitionName 'win11-avd' `
                -ImageVersionName '1.0.0'

            $result | Should -Be '/subscriptions/sub-123/resourceGroups/rg-gallery/providers/Microsoft.Compute/galleries/gal_images/images/win11-avd/versions/1.0.0'
        }

        It 'Should include all segments in the reference ID' {
            $result = Get-AVDImageReference `
                -GallerySubscriptionId 'abc' `
                -GalleryResourceGroupName 'def' `
                -GalleryName 'ghi' `
                -ImageDefinitionName 'jkl' `
                -ImageVersionName '2.0.0'

            $result | Should -Match 'abc'
            $result | Should -Match 'def'
            $result | Should -Match 'ghi'
            $result | Should -Match 'jkl'
            $result | Should -Match '2.0.0'
        }
    }
}
