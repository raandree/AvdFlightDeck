# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Initial project scaffolding with modular PowerShell architecture
- Parameter JSON files for Internal, External, and Defence host pool categories
- Common parameter file for shared settings (image gallery, monitoring, authentication)
- `AVDHostPool.Logging` module for structured file and console logging
- `AVDHostPool.Menu` module for interactive console menu system
- `AVDHostPool.Validation` module for pre-flight Azure resource validation
- `AVDHostPool.ImageResolver` module for Azure Compute Gallery image selection
- `AVDHostPool.Provisioner` module for host pool, application group, workspace, and session host deployment
- `AVDHostPool.Monitoring` module for Azure Monitoring Agent installation and DCR association
- Main entry point `Deploy-AVDHostPool.ps1` with full orchestration pipeline
- Non-interactive mode support via `-NonInteractive` switch
- Pester unit tests for all modules
