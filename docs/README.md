# AVD Host Pool Deployment Toolkit

Parametrised Azure Virtual Desktop host pool deployment for three isolated categories: **Internal**, **External**, and **Defence**. Each category has its own network, domain configuration, and parameter file while sharing a common custom image from an Azure Compute Gallery.

## Features

- Interactive console menus with colour-coded category selection
- Three-category deployment model with dedicated VNet isolation
- Shared custom image from Azure Compute Gallery (cross-subscription)
- Active Directory domain join via `JsonADDomainExtension`
- Azure Monitoring Agent auto-installation with Data Collection Rule association
- JSON-based parameter files with pre-flight validation
- Batch VM provisioning with configurable retry and concurrency
- Full `WhatIf` / `Confirm` support on every state-changing operation
- Structured logging to file and console

## Prerequisites

| Requirement | Minimum Version |
|---|---|
| PowerShell | 7.0 |
| Az.Accounts | latest |
| Az.DesktopVirtualization | latest |
| Az.Compute | latest |
| Az.Network | latest |
| Az.Monitor | latest |
| Az.Resources | latest |
| Pester (tests only) | 5.0 |

Install all Azure modules:

```powershell
Install-Module -Name Az -Scope CurrentUser -Force
```

## Quick Start

### Interactive mode

```powershell
.\Deploy-AVDHostPool.ps1
```

The toolkit presents an interactive menu where you select the category, review the configuration, and confirm before deployment begins.

### Non-interactive mode (CI/CD)

```powershell
.\Deploy-AVDHostPool.ps1 -Category 'Internal' -NonInteractive -ImageVersion '1.0.0'
```

### Dry-run

```powershell
.\Deploy-AVDHostPool.ps1 -Category 'External' -NonInteractive -ImageVersion '1.0.0' -WhatIf
```

## Repository Structure

```text
├── Deploy-AVDHostPool.ps1          # Main orchestrator entry point
├── parameters/
│   ├── internal.hostpool.json      # Internal category parameters
│   ├── external.hostpool.json      # External category parameters
│   ├── defence.hostpool.json       # Defence category parameters
│   └── common.json                 # Shared gallery, monitoring, auth settings
├── modules/
│   ├── AVDHostPool.Logging/        # Structured logging module
│   ├── AVDHostPool.Menu/           # Interactive console UI module
│   ├── AVDHostPool.Validation/     # Pre-flight validation module
│   ├── AVDHostPool.ImageResolver/  # Compute Gallery image resolver
│   ├── AVDHostPool.Provisioner/    # Resource provisioning engine
│   └── AVDHostPool.Monitoring/     # AMA installation module
├── tests/
│   ├── Unit/                       # Pester unit tests per module
│   └── Integration/                # End-to-end flow tests
├── docs/
│   ├── README.md                   # This file
│   ├── PARAMETER-REFERENCE.md      # Full parameter schema docs
│   └── ARCHITECTURE.md             # Architecture and design docs
└── logs/                           # Runtime log files (gitignored)
```

## Deployment Pipeline

The orchestrator follows a nine-step pipeline:

1. **Category Selection** — interactive menu or `-Category` parameter
2. **Load Parameters** — merges category JSON with common JSON
3. **Pre-flight Validation** — Azure connection, network, gallery, parameter schema
4. **Image Version Selection** — lists gallery versions or accepts `-ImageVersion`
5. **Deployment Confirmation** — summary table with Y/N prompt
6. **Domain Join Credentials** — Key Vault retrieval or interactive prompt
7. **Provision Resources** — Resource Group → Host Pool → App Group → Workspace → Session Hosts
8. **AMA Installation** — Azure Monitoring Agent extension + DCR association per VM
9. **Completion Summary** — results table with per-step status and timing

## Configuration

Edit the JSON files in `parameters/` to match your environment. See [PARAMETER-REFERENCE.md](PARAMETER-REFERENCE.md) for the full schema.

Key values to customise:

- Host pool names and resource groups
- VNet and subnet references
- Domain join settings (domain, OU path, UPN)
- Gallery subscription and image definition
- Key Vault name and secret name for domain join credentials
- Monitoring workspace and DCR IDs

## Testing

Run all unit tests:

```powershell
Invoke-Pester -Path ./tests/Unit -Output Detailed
```

Run integration tests:

```powershell
Invoke-Pester -Path ./tests/Integration -Output Detailed
```

## Logging

Logs are written to `logs/` with timestamped filenames. Set the log level via the `-LogLevel` parameter:

```powershell
.\Deploy-AVDHostPool.ps1 -LogLevel 'Debug'
```

Levels: `Debug`, `Information` (default), `Warning`, `Error`.

## Versioning

This project uses [GitVersion](https://gitversion.net/) in Mainline mode with [Conventional Commits](https://www.conventionalcommits.org/).

| Prefix | Bump |
|---|---|
| `feat:` | Minor |
| `fix:` | Patch |
| `BREAKING CHANGE:` | Major |

## License

Internal use only. All rights reserved.
