# Project Brief — AVD Host Pool Deployment Toolkit

## Project Name

**AVD-HostPool-Deployer** — Azure Virtual Desktop Parametrized Host Pool Deployment Solution

## Project Overview

A comprehensive PowerShell-based toolkit for deploying parametrized Azure Virtual Desktop (AVD) host pools across three distinct environment categories: **Internal**, **External**, and **Defence**. Each category operates on dedicated network infrastructure but shares a common custom image sourced from a centralized Azure Compute Gallery.

## Core Requirements

### 1. Host Pool Categories

| Category | Purpose | Network Isolation |
|----------|---------|-------------------|
| **Internal** | Corporate employees, internal line-of-business apps | Dedicated internal VNet/subnet |
| **External** | External contractors, partners, vendor access | Dedicated external VNet/subnet (DMZ-like) |
| **Defence** | High-security workloads, classified/restricted access | Dedicated hardened VNet/subnet |

### 2. Shared Custom Image

- All host pool categories consume the **same golden image** from an **Azure Compute Gallery** (formerly Shared Image Gallery)
- The image gallery is centrally managed and may reside in a different subscription or resource group
- Image versions must be selectable during deployment

### 3. Domain Join

- All session hosts **must** be domain-joined (Active Directory or Azure AD Domain Services)
- Domain join credentials and OU path are supplied via parameter files
- Support for both traditional AD join and hybrid Azure AD join scenarios

### 4. Azure Monitoring Agent (AMA)

- After host pool and session host deployment, the **Azure Monitoring Agent** must be installed automatically
- AMA configuration should include Data Collection Rule (DCR) association
- Log Analytics workspace ID and key supplied via parameter files

### 5. Parameter-Driven Architecture

- **All inputs** come through JSON parameter files
- Separate parameter files per host pool category (internal, external, defence)
- Parameter files define: resource group, location, VNet/subnet, host pool settings, session host count, VM size, domain join details, monitoring config, tags, etc.

### 6. Interactive User Interface

- Deployment selections made through **interactive console menus**
- Menu-driven selection for: environment category, image version, host pool type, validation toggle, etc.
- Colour-coded output, progress indicators, and confirmation prompts
- Professional look and feel using PowerShell console UI techniques (e.g., `Out-GridView`, custom menus, or PSMenu-style interfaces)

## Success Criteria

- [ ] Deploy AVD host pools for all three categories from a single toolkit
- [ ] All configuration externalized to JSON parameter files
- [ ] Session hosts domain-joined during provisioning
- [ ] Azure Monitoring Agent installed and configured post-deployment
- [ ] Interactive menu system for deployment selection
- [ ] Idempotent — re-runnable without creating duplicates
- [ ] Comprehensive logging and error handling
- [ ] Modular, testable PowerShell code following approved coding standards
- [ ] Works on PowerShell 7+ (cross-platform compatible where possible)

## Out of Scope (Initial Release)

- Image creation/management (images are pre-built in the gallery)
- VNet/subnet creation (networks are pre-provisioned)
- Azure AD Conditional Access or MFA configuration
- FSLogix profile container setup
- Application layering / MSIX app attach
- CI/CD pipeline integration (future enhancement)

## Stakeholders

- **Infrastructure Team** — Consumers of the toolkit, deploy host pools
- **Security Team** — Define Defence host pool requirements and network segmentation
- **Desktop Engineering** — Manage custom images in the Compute Gallery
- **Operations** — Monitor deployed host pools via AMA/Log Analytics
