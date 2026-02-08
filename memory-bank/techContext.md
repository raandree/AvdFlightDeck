# Tech Context — AVD Host Pool Deployment Toolkit

## Technologies Used

### Primary Language

- **PowerShell 7+** (pwsh) — Primary development and execution runtime
- Backward compatibility with **Windows PowerShell 5.1** where feasible, but PowerShell 7+ is the target

### Azure PowerShell Modules (Required)

| Module | Purpose | Min Version |
|--------|---------|-------------|
| `Az.Accounts` | Authentication, subscription context | Latest |
| `Az.DesktopVirtualization` | Host pool, application group, workspace management | Latest |
| `Az.Compute` | VM creation, Compute Gallery, VM extensions | Latest |
| `Az.Network` | NIC creation, VNet/subnet validation | Latest |
| `Az.Monitor` | Data Collection Rule association | Latest |
| `Az.Resources` | Resource group operations, tagging | Latest |

### Development & Testing Tools

| Tool | Purpose |
|------|---------|
| `Pester` (v5+) | Unit and integration testing |
| `PSScriptAnalyzer` | Static code analysis and linting |
| `GitVersion` | Automated semantic versioning |
| `platyPS` | Markdown-based help generation (optional) |

### Azure Services Consumed

| Service | Role in Solution |
|---------|------------------|
| **Azure Virtual Desktop** | Host pools, application groups, workspaces, session hosts |
| **Azure Compute Gallery** | Centralized custom image storage and distribution |
| **Azure Virtual Machines** | Session host VMs |
| **Azure Virtual Network** | Dedicated VNets/subnets per host pool category |
| **Azure Monitor** | AMA agent, Data Collection Rules, Log Analytics workspace |
| **Active Directory / Azure AD DS** | Domain join for session hosts |
| **Azure Key Vault** (optional) | Secure storage for domain join credentials |

## Development Setup

### Prerequisites

```powershell
# PowerShell 7+ required
$PSVersionTable.PSVersion  # Must be >= 7.0

# Install required Azure modules
Install-Module -Name Az.Accounts -Force -Scope CurrentUser
Install-Module -Name Az.DesktopVirtualization -Force -Scope CurrentUser
Install-Module -Name Az.Compute -Force -Scope CurrentUser
Install-Module -Name Az.Network -Force -Scope CurrentUser
Install-Module -Name Az.Monitor -Force -Scope CurrentUser
Install-Module -Name Az.Resources -Force -Scope CurrentUser

# Install dev/test tools
Install-Module -Name Pester -Force -Scope CurrentUser -MinimumVersion 5.0.0
Install-Module -Name PSScriptAnalyzer -Force -Scope CurrentUser
```

### VS Code Extensions (Recommended)

- `ms-vscode.powershell` — PowerShell language support
- `ms-azuretools.vscode-azure-github-copilot` — Azure Copilot integration
- `DavidAnson.vscode-markdownlint` — Markdown linting

### Environment Variables (Optional)

```powershell
# If using service principal authentication for non-interactive mode
$env:AZURE_TENANT_ID = '<tenant-id>'
$env:AZURE_CLIENT_ID = '<client-id>'
$env:AZURE_CLIENT_SECRET = '<client-secret>'
$env:AZURE_SUBSCRIPTION_ID = '<subscription-id>'
```

## Technical Constraints

### 1. Network Isolation

- Each host pool category (Internal, External, Defence) **must** deploy into its own pre-provisioned VNet/subnet
- The toolkit does **not** create or modify VNets — it validates their existence and deploys into them
- Cross-VNet peering or connectivity is not managed by this toolkit

### 2. Image Gallery Access

- The Azure Compute Gallery may reside in a **different subscription** or **different resource group** than the host pool
- The deploying identity must have `Reader` + `Compute Gallery Image Reader` permissions on the gallery
- Image versions must be replicated to the target region before deployment

### 3. Domain Join Requirements

- Session hosts require domain join at provisioning time via the `JsonADDomainExtension` VM extension
- Domain join credentials (username, password) must be available at deployment time
- The target OU path must be pre-created in Active Directory
- DNS resolution to domain controllers must work from the session host's subnet

### 4. Azure Monitoring Agent

- AMA requires a **Data Collection Rule (DCR)** to be pre-created
- DCR must be associated with a Log Analytics workspace
- The `AzureMonitorWindowsAgent` VM extension is deployed post-VM-creation
- DCR association is a separate ARM operation after AMA installation

### 5. Azure API Rate Limits

- Large deployments (many session hosts) must handle Azure API throttling
- Implement retry logic with exponential backoff for ARM operations
- Consider deploying session hosts in batches (e.g., 5 at a time)

### 6. Permissions Required

| Operation | Required RBAC Role |
|-----------|-------------------|
| Deploy host pool | Desktop Virtualization Contributor |
| Create VMs | Virtual Machine Contributor |
| Join VNet/subnet | Network Contributor (or custom) |
| Read Compute Gallery images | Compute Gallery Image Reader |
| Install VM extensions | Virtual Machine Contributor |
| Associate DCR | Monitoring Contributor |

## Dependencies

### Runtime Dependencies

```text
PowerShell >= 7.0
Az.Accounts >= 3.0
Az.DesktopVirtualization >= 5.0
Az.Compute >= 8.0
Az.Network >= 7.0
Az.Monitor >= 5.0
Az.Resources >= 7.0
```

### Development Dependencies

```text
Pester >= 5.6
PSScriptAnalyzer >= 1.22
GitVersion >= 6.0 (CLI tool)
```

## Parameter File Schema (JSON)

### Category-Specific Parameters (e.g., `internal.hostpool.json`)

```json
{
  "hostPool": {
    "name": "hp-internal-prod-01",
    "resourceGroupName": "rg-avd-internal-prod",
    "location": "westeurope",
    "type": "Pooled",
    "loadBalancerType": "BreadthFirst",
    "maxSessionLimit": 10,
    "validationEnvironment": false,
    "preferredAppGroupType": "Desktop",
    "tags": {
      "Environment": "Production",
      "Category": "Internal",
      "ManagedBy": "AVD-Deployer"
    }
  },
  "sessionHosts": {
    "count": 5,
    "vmSize": "Standard_D4s_v5",
    "namePrefix": "vm-int-",
    "osDiskType": "Premium_LRS",
    "availabilityZone": "1"
  },
  "network": {
    "vnetResourceGroupName": "rg-network-prod",
    "vnetName": "vnet-internal-prod",
    "subnetName": "snet-avd-internal"
  },
  "domainJoin": {
    "domainName": "corp.contoso.com",
    "ouPath": "OU=AVD-Internal,OU=Computers,DC=corp,DC=contoso,DC=com",
    "domainJoinUserPrincipalName": "avdjoin@corp.contoso.com"
  }
}
```

### Common Parameters (`common.json`)

```json
{
  "imageGallery": {
    "subscriptionId": "<gallery-subscription-id>",
    "resourceGroupName": "rg-image-gallery",
    "galleryName": "gal_corporate_images",
    "imageDefinitionName": "win11-avd-multisession"
  },
  "monitoring": {
    "logAnalyticsWorkspaceId": "<workspace-resource-id>",
    "dataCollectionRuleId": "<dcr-resource-id>"
  },
  "authentication": {
    "useKeyVault": true,
    "keyVaultName": "kv-avd-secrets",
    "domainJoinPasswordSecretName": "avd-domain-join-password"
  }
}
```

## Tool Usage Patterns

### Azure Authentication

```powershell
# Interactive (default)
Connect-AzAccount -TenantId $tenantId

# Service Principal (non-interactive)
$credential = New-Object PSCredential($clientId, $secureSecret)
Connect-AzAccount -ServicePrincipal -Credential $credential -TenantId $tenantId

# Managed Identity (Azure-hosted automation)
Connect-AzAccount -Identity
```

### ARM Deployment Pattern

```powershell
# Use Az PowerShell cmdlets directly (not ARM templates)
# This gives maximum control and error handling per resource
New-AzWvdHostPool @hostPoolParams
New-AzWvdApplicationGroup @appGroupParams
New-AzWvdWorkspace @workspaceParams
```

### VM Extension Installation Pattern

```powershell
# Domain Join Extension
Set-AzVMExtension -ExtensionType 'JsonADDomainExtension' ...

# Azure Monitoring Agent Extension
Set-AzVMExtension -ExtensionType 'AzureMonitorWindowsAgent' ...
```
