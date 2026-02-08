# Product Context — AVD Host Pool Deployment Toolkit

## Why This Project Exists

Organizations deploying Azure Virtual Desktop at scale face a recurring challenge: host pool provisioning is repetitive, error-prone, and inconsistent when done manually through the Azure Portal. Different teams (internal, external-facing, defence/security) require isolated environments with distinct network configurations, yet share the same base image and monitoring requirements.

This toolkit eliminates manual provisioning by providing a **single, parametrized, interactive PowerShell solution** that standardizes AVD host pool deployment across all environment categories.

## Problems It Solves

### 1. Configuration Drift

Without a standardized deployment tool, each host pool deployment introduces subtle differences — wrong VM sizes, missing tags, incorrect subnet assignments, or forgotten monitoring agents. Parameter-driven deployment eliminates this drift.

### 2. Operational Complexity

Deploying an AVD host pool involves orchestrating multiple Azure resources (host pool, application group, workspace, session hosts, VM extensions, network interfaces, domain join, monitoring). This toolkit orchestrates the entire chain in a single, repeatable workflow.

### 3. Security Segmentation Enforcement

The three host pool categories (Internal, External, Defence) exist for security reasons. Manual deployment risks cross-wiring networks. The toolkit enforces correct network assignment by reading from pre-validated parameter files.

### 4. Lack of Interactive Guidance

Infrastructure operators need clear, guided workflows — not raw CLI commands. The interactive menu system provides selection dialogs, confirmations, and progress feedback that reduce operator error.

### 5. Post-Deployment Gaps

Forgetting to install the Azure Monitoring Agent is a common post-deployment oversight. This toolkit makes AMA installation an automatic, non-optional step in the deployment pipeline.

## How It Should Work

### User Journey

```text
1. Operator launches the main deployment script
2. Interactive menu presents available deployment categories:
   ┌──────────────────────────────────────┐
   │  AVD Host Pool Deployment Toolkit    │
   │  ─────────────────────────────────   │
   │  [1] Internal Host Pool             │
   │  [2] External Host Pool             │
   │  [3] Defence Host Pool              │
   │  [Q] Quit                           │
   └──────────────────────────────────────┘
3. After category selection, the parameter JSON for that category is loaded
4. Operator selects the image version from the Compute Gallery
5. Operator reviews the deployment summary (host pool name, VM count, VNet, etc.)
6. Operator confirms deployment
7. Toolkit provisions:
   a. Host Pool (with validation or production settings)
   b. Application Group (Desktop type)
   c. Workspace assignment
   d. Session Hosts (VMs) — domain-joined
   e. Azure Monitoring Agent extension
8. Deployment summary is displayed with success/failure status
9. Logs are written to a timestamped log file
```

### User Experience Goals

- **Zero ambiguity** — Every selection has clear labels and descriptions
- **Fail-safe** — Confirmations before destructive or costly operations
- **Transparent** — Real-time progress output with verbose logging
- **Recoverable** — If a step fails, the operator knows exactly what happened and can re-run
- **Fast feedback** — Pre-flight validation checks before provisioning begins (subscription access, VNet existence, image availability, domain reachability)

## Target Users

| User | Role | Interaction |
|------|------|-------------|
| **Infrastructure Engineer** | Primary operator | Runs the toolkit, selects options, monitors deployment |
| **Cloud Architect** | Parameter author | Defines and maintains the JSON parameter files |
| **Security Analyst** | Reviewer | Validates Defence host pool parameters and network isolation |
| **Service Desk** | Escalation support | Reviews deployment logs when end-user issues arise |

## Key Design Decisions

1. **PowerShell over Bicep/Terraform** — The team's primary skillset is PowerShell; the toolkit must be immediately usable without learning a new DSL
2. **JSON over YAML for parameters** — JSON is natively supported by `ConvertFrom-Json` and widely understood; no external module dependencies
3. **Interactive menus over pure CLI flags** — Reduces operator error; complex deployments benefit from guided workflows
4. **Single image gallery, multiple host pools** — Centralized image management with decentralized host pool deployment
5. **AMA over legacy MMA** — Azure Monitoring Agent is the forward-looking agent replacing the deprecated Log Analytics (MMA) agent
