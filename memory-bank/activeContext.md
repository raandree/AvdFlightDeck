# Active Context — AVD Host Pool Deployment Toolkit

## Current Work Focus

**Phase: Implementation Complete — All Code, Tests, and Documentation Written**

The project has completed all five implementation phases. All modules, the orchestrator, parameter files, Pester tests, and documentation are fully written and aligned.

## Recent Changes

- **2026-02-08**: Project initiated — Memory Bank created with all core files
- **2026-02-08**: Architecture, project brief, product context, system patterns, and tech context documented
- **2026-02-08**: Parameter file schema designed (JSON format)
- **2026-02-08**: Module structure defined (6 PowerShell modules + entry point)
- **2026-02-08**: Phase 1 complete — directory structure, `.gitignore`, `GitVersion.yml`, `CHANGELOG.md`, all parameter JSON files
- **2026-02-08**: Phase 2 complete — all 6 modules implemented with `.psm1` + `.psd1`
- **2026-02-08**: Phase 3 complete — `Deploy-AVDHostPool.ps1` orchestrator wired up
- **2026-02-08**: Phase 4 complete — 6 unit test files + 1 integration test file
- **2026-02-08**: Phase 5 complete — `README.md`, `PARAMETER-REFERENCE.md`, `ARCHITECTURE.md`

## Next Steps

### Immediate

1. **Run Pester tests** — validate all unit and integration tests pass
2. **Run PSScriptAnalyzer** — verify conformance with coding standards
3. **Git commit** — initial commit with conventional commit message

### Short-Term

4. **Environment testing** — test with real Azure subscription
5. **Customise parameter files** — replace placeholder values with real environment values
6. **CI/CD integration** — add GitHub Actions or Azure DevOps pipeline

## Active Decisions and Considerations

### Resolved Decisions

- ✅ PowerShell 7+ as the target runtime (not Windows PowerShell 5.1)
- ✅ JSON parameter files (not YAML, not CSV)
- ✅ Console-based interactive menus (not GUI/WPF)
- ✅ Domain join credentials from Key Vault (with interactive fallback)
- ✅ Batch VM deployment with configurable batch size and retry
- ✅ Cross-subscription gallery access with context save/restore in `finally`
- ✅ Tags converted from PSCustomObject to hashtable in orchestrator
- ✅ `ShouldProcess` on all state-changing functions
- ✅ Az module mocking in tests via `New-Module -ScriptBlock {} | Import-Module`

## Important Patterns and Preferences

- Follow all PowerShell coding standards from the instruction files (approved verbs, `[CmdletBinding()]`, comment-based help, 4-space indentation, One True Brace Style)
- Use `camelCase` for local variables, `PascalCase` for function and parameter names
- Wrap interpolated string values in single quotes within `Write-Verbose`/`Write-Warning` messages
- Return `[PSCustomObject]` from functions, not formatted strings
- Use splatting for cmdlets with many parameters
- Implement `SupportsShouldProcess` for any state-changing functions
- All parameter validation via `[Validate*()]` attributes

## Learnings and Project Insights

- The Azure Compute Gallery API requires explicit subscription context switching when the gallery is in a different subscription than the deployment target
- `New-AzWvdHostPool` requires a registration token to be generated for session host enrollment
- The `JsonADDomainExtension` VM extension requires the domain join password as a **plain-text protected setting** (not a SecureString), which is a security consideration that Key Vault integration addresses
- Data Collection Rule association is a separate API call (`New-AzDataCollectionRuleAssociation`) after the AMA extension is installed
