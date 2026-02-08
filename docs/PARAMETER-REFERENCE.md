# Parameter Reference

This document describes every field in the JSON parameter files used by the AVD Host Pool Deployment Toolkit.

## File Overview

| File | Purpose |
|---|---|
| `internal.hostpool.json` | Internal category host pool settings |
| `external.hostpool.json` | External category host pool settings |
| `defence.hostpool.json` | Defence category host pool settings |
| `common.json` | Shared gallery, monitoring, authentication, and deployment settings |

## Category Parameter Files

Each category file (`internal`, `external`, `defence`) shares the same schema.

### hostPool

| Field | Type | Required | Description |
|---|---|---|---|
| `name` | string | Yes | Host pool resource name |
| `friendlyName` | string | No | Display name shown to users |
| `description` | string | No | Host pool description |
| `resourceGroupName` | string | Yes | Target resource group |
| `location` | string | Yes | Azure region (e.g. `westeurope`) |
| `type` | string | Yes | `Pooled` or `Personal` |
| `loadBalancerType` | string | Yes | `BreadthFirst` or `DepthFirst` |
| `maxSessionLimit` | integer | Yes | Maximum sessions per host |
| `validationEnvironment` | boolean | No | `true` for validation ring |
| `preferredAppGroupType` | string | No | `Desktop` or `RailApplications` |
| `startVMOnConnect` | boolean | No | Auto-start VMs when users connect |
| `tags` | object | No | Key-value tags applied to all resources |

### workspace

| Field | Type | Required | Description |
|---|---|---|---|
| `name` | string | Yes | Workspace resource name |
| `friendlyName` | string | No | Display name shown to users |

### sessionHosts

| Field | Type | Required | Description |
|---|---|---|---|
| `count` | integer | Yes | Number of session host VMs to create |
| `vmSize` | string | Yes | Azure VM size (e.g. `Standard_D4s_v5`) |
| `namePrefix` | string | Yes | VM name prefix; index appended automatically |
| `osDiskType` | string | Yes | Managed disk type (e.g. `Premium_LRS`) |
| `osDiskSizeGB` | integer | No | OS disk size in GB |
| `availabilityZone` | string | No | Availability Zone (`1`, `2`, or `3`) |
| `licenseType` | string | No | Licence type (e.g. `Windows_Client`) |
| `securityType` | string | No | `TrustedLaunch` or `Standard` |
| `secureBootEnabled` | boolean | No | Enable Secure Boot (TrustedLaunch) |
| `vTpmEnabled` | boolean | No | Enable vTPM (TrustedLaunch) |

### network

| Field | Type | Required | Description |
|---|---|---|---|
| `vnetResourceGroupName` | string | Yes | Resource group containing the VNet |
| `vnetName` | string | Yes | Virtual network name |
| `subnetName` | string | Yes | Subnet name for session host NICs |

### domainJoin

| Field | Type | Required | Description |
|---|---|---|---|
| `domainName` | string | Yes | Active Directory domain FQDN |
| `ouPath` | string | Yes | Distinguished name of the target OU |
| `domainJoinUserPrincipalName` | string | Yes | UPN of the domain join service account |

## Common Parameter File (`common.json`)

### imageGallery

| Field | Type | Required | Description |
|---|---|---|---|
| `subscriptionId` | string | Yes | Subscription hosting the Compute Gallery |
| `resourceGroupName` | string | Yes | Resource group of the Compute Gallery |
| `galleryName` | string | Yes | Azure Compute Gallery name |
| `imageDefinitionName` | string | Yes | Image definition to use |

### monitoring

| Field | Type | Required | Description |
|---|---|---|---|
| `logAnalyticsWorkspaceId` | string | Yes | Full ARM resource ID of the Log Analytics Workspace |
| `dataCollectionRuleId` | string | Yes | Full ARM resource ID of the Data Collection Rule |

### authentication

| Field | Type | Required | Description |
|---|---|---|---|
| `useKeyVault` | boolean | Yes | `true` to retrieve domain join password from Key Vault |
| `keyVaultName` | string | Yes | Key Vault resource name |
| `domainJoinPasswordSecretName` | string | Yes | Secret name containing the domain join password |

### deployment

| Field | Type | Required | Description |
|---|---|---|---|
| `batchSize` | integer | No | Number of VMs to deploy in parallel per batch |
| `retryCount` | integer | No | Maximum retry attempts for transient failures |
| `retryDelaySeconds` | integer | No | Delay between retries in seconds |

## Category Differences

| Setting | Internal | External | Defence |
|---|---|---|---|
| VM Count | 5 | 3 | 4 |
| VM Size | Standard_D4s_v5 | Standard_D4s_v5 | Standard_D8s_v5 |
| Load Balancer | BreadthFirst | BreadthFirst | DepthFirst |
| Max Sessions | 10 | 8 | 6 |
| VNet | vnet-internal-prod | vnet-external-prod | vnet-defence-prod |
| Domain | corp.contoso.com | corp.contoso.com | secure.contoso.com |
| Availability Zone | 1 | 2 | 3 |
| Start VM on Connect | Yes | Yes | No |
| Extra Tags | — | — | Classification=Restricted |
