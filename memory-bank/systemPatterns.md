# System Patterns — AVD Host Pool Deployment Toolkit

## Architecture Overview

```text
┌─────────────────────────────────────────────────────────────────────┐
│                     AVD-HostPool-Deployer                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────────┐  │
│  │  Entry Point  │  │  Interactive  │  │  Parameter Loader        │  │
│  │  Deploy-      │──│  Menu System │──│  (JSON files)            │  │
│  │  AVDHostPool  │  │              │  │                          │  │
│  └──────┬───────┘  └──────────────┘  └──────────────────────────┘  │
│         │                                                           │
│  ┌──────▼──────────────────────────────────────────────────────┐   │
│  │                    Orchestration Layer                       │   │
│  │  ┌────────────┐ ┌────────────┐ ┌────────────┐ ┌──────────┐ │   │
│  │  │ Pre-flight │ │ Host Pool  │ │ Session    │ │ Post-    │ │   │
│  │  │ Validation │→│ Provisioner│→│ Host       │→│ Deploy   │ │   │
│  │  │            │ │            │ │ Provisioner│ │ (AMA)    │ │   │
│  │  └────────────┘ └────────────┘ └────────────┘ └──────────┘ │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │                    Supporting Services                       │   │
│  │  ┌────────────┐ ┌────────────┐ ┌────────────┐ ┌──────────┐ │   │
│  │  │ Logging    │ │ Image      │ │ Network    │ │ Domain   │ │   │
│  │  │ Service    │ │ Resolver   │ │ Validator  │ │ Join     │ │   │
│  │  │            │ │ (Gallery)  │ │            │ │ Handler  │ │   │
│  │  └────────────┘ └────────────┘ └────────────┘ └──────────┘ │   │
│  └──────────────────────────────────────────────────────────────┘   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Project Structure

```text
AVD-HostPool-Deployer/
├── Deploy-AVDHostPool.ps1            # Main entry point script
├── parameters/
│   ├── internal.hostpool.json        # Internal host pool parameters
│   ├── external.hostpool.json        # External host pool parameters
│   ├── defence.hostpool.json         # Defence host pool parameters
│   └── common.json                   # Shared settings (gallery, monitoring)
├── modules/
│   ├── AVDHostPool.Menu/
│   │   ├── AVDHostPool.Menu.psm1     # Interactive menu functions
│   │   └── AVDHostPool.Menu.psd1     # Module manifest
│   ├── AVDHostPool.Validation/
│   │   ├── AVDHostPool.Validation.psm1  # Pre-flight validation
│   │   └── AVDHostPool.Validation.psd1
│   ├── AVDHostPool.Provisioner/
│   │   ├── AVDHostPool.Provisioner.psm1 # Core deployment logic
│   │   └── AVDHostPool.Provisioner.psd1
│   ├── AVDHostPool.ImageResolver/
│   │   ├── AVDHostPool.ImageResolver.psm1 # Compute Gallery image resolution
│   │   └── AVDHostPool.ImageResolver.psd1
│   ├── AVDHostPool.Monitoring/
│   │   ├── AVDHostPool.Monitoring.psm1  # AMA installation & DCR association
│   │   └── AVDHostPool.Monitoring.psd1
│   └── AVDHostPool.Logging/
│       ├── AVDHostPool.Logging.psm1   # Logging infrastructure
│       └── AVDHostPool.Logging.psd1
├── tests/
│   ├── Unit/
│   │   ├── Menu.Tests.ps1
│   │   ├── Validation.Tests.ps1
│   │   ├── Provisioner.Tests.ps1
│   │   ├── ImageResolver.Tests.ps1
│   │   ├── Monitoring.Tests.ps1
│   │   └── Logging.Tests.ps1
│   └── Integration/
│       └── DeploymentFlow.Tests.ps1
├── logs/                              # Timestamped deployment logs
├── docs/
│   ├── README.md                      # Usage documentation
│   ├── PARAMETER-REFERENCE.md         # Parameter file schema documentation
│   └── ARCHITECTURE.md                # Architecture decision records
├── memory-bank/                       # Memory Bank (project context)
├── CHANGELOG.md
├── GitVersion.yml
└── .gitignore
```

## Key Technical Decisions

### Decision 1: Modular PowerShell Architecture

**Decision**: Split functionality into separate PowerShell modules rather than a monolithic script.

**Rationale**:

- Each module has a single responsibility (SOLID)
- Modules can be unit-tested independently
- Easier to maintain and extend
- Modules can be reused in other automation

### Decision 2: JSON Parameter Files with Schema Validation

**Decision**: Use JSON files for all deployment parameters with runtime schema validation.

**Rationale**:

- JSON is natively parseable in PowerShell via `ConvertFrom-Json`
- No external dependencies required
- Human-readable and version-controllable
- Schema validation catches errors before deployment starts

### Decision 3: Orchestration Pipeline Pattern

**Decision**: Deploy resources in a strict sequential pipeline: Validate → Host Pool → Session Hosts → AMA.

**Rationale**:

- Each step depends on the previous step's output (host pool token, VM resource IDs)
- Sequential execution allows clean error handling and rollback awareness
- Progress reporting is straightforward

### Decision 4: Interactive Console Menus (Not GUI)

**Decision**: Use PowerShell console-based menus with colour-coded output.

**Rationale**:

- Works in any terminal (local, SSH, Azure Cloud Shell)
- No WPF/WinForms dependency
- Accessible to operators who prefer terminal workflows
- Can be bypassed with `-NonInteractive` flag for automation scenarios

### Decision 5: Azure Monitoring Agent (AMA) over MMA

**Decision**: Use the Azure Monitoring Agent exclusively; do not support the legacy Microsoft Monitoring Agent.

**Rationale**:

- MMA is deprecated and scheduled for retirement
- AMA supports Data Collection Rules (DCR) for granular log routing
- AMA is the strategic direction for Azure monitoring

## Design Patterns in Use

### 1. Strategy Pattern — Host Pool Categories

Each host pool category (Internal, External, Defence) uses the same deployment logic but different parameter sets. The parameter file acts as the "strategy" that configures the deployment behavior.

### 2. Pipeline Pattern — Deployment Orchestration

The deployment flows through discrete stages (validation → provisioning → post-deploy), each stage passing context to the next.

### 3. Factory Pattern — Session Host Creation

Session hosts are created from a template (custom image + VM configuration), with the parameter file providing the factory configuration.

### 4. Observer Pattern — Logging

All modules emit structured log events that the logging service captures, formats, and persists.

### 5. Template Method Pattern — Menu System

The menu system defines the skeleton of the interaction flow, with specific selections plugged in per host pool category.

## Component Relationships

```text
Deploy-AVDHostPool.ps1
  ├── imports → AVDHostPool.Menu (user interaction)
  ├── imports → AVDHostPool.Validation (pre-flight checks)
  ├── imports → AVDHostPool.ImageResolver (gallery image selection)
  ├── imports → AVDHostPool.Provisioner (ARM/Az deployment)
  ├── imports → AVDHostPool.Monitoring (AMA extension)
  └── imports → AVDHostPool.Logging (cross-cutting)

AVDHostPool.Provisioner
  ├── depends on → Az.DesktopVirtualization (host pool, app group, workspace)
  ├── depends on → Az.Compute (VM creation)
  ├── depends on → Az.Network (NIC creation)
  └── depends on → Domain Join logic (VM extension or inline)

AVDHostPool.ImageResolver
  └── depends on → Az.Compute (Compute Gallery API)

AVDHostPool.Monitoring
  ├── depends on → Az.Compute (VM extensions)
  └── depends on → Az.Monitor (DCR association)

AVDHostPool.Validation
  ├── depends on → Az.Accounts (subscription check)
  ├── depends on → Az.Network (VNet/subnet validation)
  └── depends on → Az.Compute (image gallery check)
```

## Critical Implementation Paths

### Path 1: Happy Path Deployment

1. Load parameter file → Validate schema → Authenticate to Azure → Validate pre-reqs → Select image version → Deploy host pool → Deploy session hosts (domain-joined) → Install AMA → Output summary

### Path 2: Validation Failure

1. Load parameter file → Validate schema → **Fail** → Display errors → Exit with non-zero code

### Path 3: Partial Deployment Recovery

1. Load parameter file → Validate → Deploy host pool → Deploy session hosts → **VM creation fails for host 3 of 5** → Log failure → Continue with remaining hosts → AMA on successful hosts → Output partial success summary

### Path 4: Non-Interactive / Automation Mode

1. Script called with `-NonInteractive` and `-ParameterFile` flags → Skip menus → Full automated deployment → Structured JSON output for pipeline consumption
