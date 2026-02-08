# Architecture

This document describes the design of the AVD Host Pool Deployment Toolkit, its module structure, data flow, and key technical decisions.

## Design Principles

- **Modular** — every concern lives in a dedicated PowerShell module with explicit exports
- **Idempotent** — every provisioning function checks for existing resources before creating
- **Safe** — all state-changing functions support `ShouldProcess` (`WhatIf` / `Confirm`)
- **Testable** — Azure API calls are isolated behind module boundaries so they can be mocked
- **Extensible** — new categories or post-deployment steps require only a new JSON file or module

## Module Dependency Graph

```text
Deploy-AVDHostPool.ps1
    ├── AVDHostPool.Logging
    ├── AVDHostPool.Menu
    ├── AVDHostPool.Validation
    │       └── Az.Accounts, Az.Network, Az.Compute, Az.Resources
    ├── AVDHostPool.ImageResolver
    │       └── Az.Accounts, Az.Compute
    ├── AVDHostPool.Provisioner
    │       └── Az.Accounts, Az.DesktopVirtualization, Az.Compute, Az.Network, Az.Resources
    └── AVDHostPool.Monitoring
            └── Az.Accounts, Az.Compute, Az.Monitor
```

## Data Flow

```text
┌──────────────────────────────────────────────────────────────────────────┐
│  User / CI Pipeline                                                     │
│  .\Deploy-AVDHostPool.ps1 [-Category] [-NonInteractive] [-ImageVersion]│
└───────────────┬──────────────────────────────────────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  1. AVDHostPool.Menu                      │
│     Show-AVDMainMenu → selected category  │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  2. Load JSON Parameters                  │
│     {category}.hostpool.json + common.json│
│     → merged $config PSCustomObject       │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  3. AVDHostPool.Validation                │
│     Invoke-AVDPreFlightValidation         │
│     - Azure connection                    │
│     - Resource group, VNet/subnet         │
│     - Gallery & image definition          │
│     - Parameter file schema               │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  4. AVDHostPool.ImageResolver             │
│     Get-AVDImageVersion → list versions   │
│     Show-AVDImageVersionMenu → selection  │
│     Get-AVDImageReference → ARM ID        │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  5. Deployment Confirmation               │
│     Show-AVDDeploymentSummary → Y/N       │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────────────────┐
│  6. AVDHostPool.Provisioner                           │
│     New-AVDResourceGroup                              │
│     New-AVDHostPool (+ registration token)            │
│     New-AVDApplicationGroup                           │
│     New-AVDWorkspace                                  │
│     New-AVDSessionHost (batch, NIC, domain join, DSC) │
└───────────────┬───────────────────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  7. AVDHostPool.Monitoring                │
│     Install-AVDAMAExtension (per VM)      │
│     New-AVDDataCollectionRuleAssociation  │
└───────────────┬───────────────────────────┘
                │
                ▼
┌───────────────────────────────────────────┐
│  8. AVDHostPool.Menu                      │
│     Show-AVDCompletionSummary             │
└───────────────────────────────────────────┘
```

## Module Responsibilities

### AVDHostPool.Logging

Structured logging to a timestamped file and the console. Supports four log levels (`Debug`, `Information`, `Warning`, `Error`) with colour-coded console output. Module-scoped state tracks the current log file path and active level.

**Exported Functions**: `Initialize-AVDLog`, `Write-AVDLog`, `Write-AVDBanner`, `Write-AVDStatus`, `Write-AVDSection`, `Get-AVDLogPath`

### AVDHostPool.Menu

Interactive console UI built with Unicode box-drawing characters. Each category is colour-coded (Internal = Cyan, External = Yellow, Defence = Red). Provides numbered menus, progress bars, deployment summaries, and completion tables.

**Exported Functions**: `Show-AVDMainMenu`, `Show-AVDImageVersionMenu`, `Show-AVDDeploymentSummary`, `Show-AVDProgressBar`, `Show-AVDCompletionSummary`

### AVDHostPool.Validation

Pre-flight checks executed before any resources are created. Validates the Azure connection, resource group existence, VNet/subnet availability, Compute Gallery access (cross-subscription), and JSON parameter schema completeness. Results are returned as structured objects with `Check`, `Success`, and `Message` properties.

**Exported Functions**: `Test-AVDAzureConnection`, `Test-AVDResourceGroup`, `Test-AVDNetwork`, `Test-AVDImageGallery`, `Test-AVDParameterFile`, `Invoke-AVDPreFlightValidation`

### AVDHostPool.ImageResolver

Queries an Azure Compute Gallery for available image versions and constructs full ARM resource IDs. Handles cross-subscription access by saving and restoring the Azure context in a `finally` block.

**Exported Functions**: `Get-AVDImageVersion`, `Get-AVDImageReference`

### AVDHostPool.Provisioner

Core deployment engine. Creates all AVD resources in sequence: resource group, host pool (with registration token), Desktop application group, workspace, and session host VMs. VMs are deployed in configurable batches with NICs, Trusted Launch, domain join (via `JsonADDomainExtension`), and AVD agent registration (via DSC extension). Auto-increments VM names from the configured prefix.

**Exported Functions**: `New-AVDResourceGroup`, `New-AVDHostPool`, `New-AVDApplicationGroup`, `New-AVDWorkspace`, `New-AVDSessionHost`

### AVDHostPool.Monitoring

Installs the Azure Monitoring Agent (`AzureMonitorWindowsAgent`) extension on each session host VM, then creates a Data Collection Rule association. Includes exponential-backoff retry logic for transient failures. Skips DCR association if AMA installation fails for a given VM.

**Exported Functions**: `Install-AVDMonitoringAgent`, `Install-AVDAMAExtension`, `New-AVDDataCollectionRuleAssociation`

## Key Technical Decisions

### Cross-subscription gallery access

The Compute Gallery may reside in a different subscription from the deployment target. Both `Get-AVDImageVersion` and `Test-AVDImageGallery` save the current Azure context, switch to the gallery subscription, perform their work, and restore the original context in a `finally` block.

### Domain join via JsonADDomainExtension

Active Directory domain join is performed using the `Microsoft.Compute/virtualMachines/extensions` resource with type `JsonADDomainExtension`. This is the standard approach for Azure VMs and avoids the need for custom script extensions.

### Registration token lifecycle

Host pool registration tokens are generated with a 24-hour expiry. If a host pool already exists when re-deploying, a new token is generated automatically rather than failing.

### Tag conversion

JSON deserialization produces `PSCustomObject` instances for tag maps, but Azure cmdlets expect `[hashtable]`. The orchestrator converts tags immediately after loading parameters to avoid runtime errors in downstream modules.

### Retry and batch strategy

Session host VMs are created in batches (default 5) to avoid API throttling. AMA extension installation uses exponential-backoff retry (default 3 attempts, 30 second base delay) to handle transient Azure platform delays.

## Security Considerations

- Domain join passwords are stored in Azure Key Vault. Interactive fallback is available but disabled in `NonInteractive` mode.
- Trusted Launch is enabled by default on all session host VMs (`secureBootEnabled` + `vTpmEnabled`).
- Defence category VMs use `DepthFirst` load balancing and are tagged `Classification=Restricted`.
- Each category uses a separate VNet and subnet for network isolation.
- No credentials are written to log files.
