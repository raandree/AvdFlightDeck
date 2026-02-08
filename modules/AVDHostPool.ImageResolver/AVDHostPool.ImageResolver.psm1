#Requires -Version 7.0
#Requires -Modules Az.Accounts, Az.Compute

Set-StrictMode -Version Latest

function Get-AVDImageVersion {
    <#
    .SYNOPSIS
        Retrieves available image versions from an Azure Compute Gallery.

    .DESCRIPTION
        Queries the specified Azure Compute Gallery for all available versions
        of a given image definition. Handles cross-subscription access by
        temporarily switching context. Returns sorted image version objects
        with Name, Date, and ProvisioningState properties.

    .PARAMETER GallerySubscriptionId
        The subscription ID containing the Compute Gallery.

    .PARAMETER GalleryResourceGroupName
        The resource group containing the Compute Gallery.

    .PARAMETER GalleryName
        The name of the Compute Gallery.

    .PARAMETER ImageDefinitionName
        The name of the image definition to query versions for.

    .EXAMPLE
        $versions = Get-AVDImageVersion -GallerySubscriptionId '<id>' -GalleryResourceGroupName 'rg-gallery' -GalleryName 'gal_images' -ImageDefinitionName 'win11-avd'

        Retrieves all available image versions.

    .OUTPUTS
        System.Management.Automation.PSCustomObject[]
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GallerySubscriptionId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageDefinitionName
    )

    $originalContext = Get-AzContext -ErrorAction Stop

    try {
        # Switch to gallery subscription if needed
        if ($originalContext.Subscription.Id -ne $GallerySubscriptionId) {
            Write-Verbose "Switching to gallery subscription '$GallerySubscriptionId'"
            Set-AzContext -SubscriptionId $GallerySubscriptionId -ErrorAction Stop | Out-Null
        }

        $versions = Get-AzGalleryImageVersion `
            -ResourceGroupName $GalleryResourceGroupName `
            -GalleryName $GalleryName `
            -GalleryImageDefinitionName $ImageDefinitionName `
            -ErrorAction Stop

        $result = $versions | Sort-Object -Property Name -Descending | ForEach-Object {
            [PSCustomObject]@{
                Name              = $_.Name
                Id                = $_.Id
                Date              = $_.PublishingProfile.PublishedDate
                ProvisioningState = $_.ProvisioningState
                ReplicaCount      = $_.PublishingProfile.ReplicaCount
                ExcludeFromLatest = $_.PublishingProfile.ExcludeFromLatest
                StorageAccountType = $_.PublishingProfile.StorageAccountType
                TargetRegions     = ($_.PublishingProfile.TargetRegions | ForEach-Object { $_.Name }) -join ', '
            }
        }

        return $result
    } finally {
        # Always restore original context
        if ($originalContext.Subscription.Id -ne $GallerySubscriptionId) {
            Set-AzContext -SubscriptionId $originalContext.Subscription.Id -ErrorAction SilentlyContinue | Out-Null
        }
    }
}

function Get-AVDImageReference {
    <#
    .SYNOPSIS
        Builds an image reference ID for a selected gallery image version.

    .DESCRIPTION
        Constructs the full Azure resource ID for a specific image version in
        a Compute Gallery. This ID is used when creating session host VMs.

    .PARAMETER GallerySubscriptionId
        The subscription ID containing the Compute Gallery.

    .PARAMETER GalleryResourceGroupName
        The resource group containing the Compute Gallery.

    .PARAMETER GalleryName
        The name of the Compute Gallery.

    .PARAMETER ImageDefinitionName
        The name of the image definition.

    .PARAMETER ImageVersionName
        The specific version name (e.g., '1.0.0').

    .EXAMPLE
        $imageId = Get-AVDImageReference -GallerySubscriptionId '<id>' -GalleryResourceGroupName 'rg-gallery' -GalleryName 'gal_images' -ImageDefinitionName 'win11-avd' -ImageVersionName '1.0.0'

    .OUTPUTS
        System.String
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GallerySubscriptionId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryResourceGroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GalleryName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageDefinitionName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ImageVersionName
    )

    $imageId = "/subscriptions/$GallerySubscriptionId/resourceGroups/$GalleryResourceGroupName/providers/Microsoft.Compute/galleries/$GalleryName/images/$ImageDefinitionName/versions/$ImageVersionName"

    Write-Verbose "Image reference ID: '$imageId'"
    return $imageId
}
