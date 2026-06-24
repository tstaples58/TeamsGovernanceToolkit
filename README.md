# TeamsGovernanceToolkit

TeamsGovernanceToolkit is a PowerShell 7, read-only audit toolkit for reviewing Microsoft Teams governance posture across team ownership, guest exposure, sprawl, inactivity signals, and policy configuration.

## What It Does

This toolkit gathers Microsoft Teams and Microsoft 365 group data, exports structured JSON and CSV reports, and produces a governance summary plus workload manifest for each audit run.

## Why Teams Governance Matters

Unchecked Teams growth can lead to orphaned teams, excessive ownership, guest oversharing, public team sprawl, inconsistent policies, and stale collaboration spaces that are difficult to govern.

## Included Scripts

- `scripts/00-Install-Prereqs.ps1` installs or validates required modules.
- `scripts/01-Connect-Services.ps1` connects to Microsoft Graph and Microsoft Teams.
- `scripts/Invoke-TeamsGovernanceAudit.ps1` runs the full audit workflow and writes a manifest.
- `scripts/02-Export-TeamsInventory.ps1` exports Teams-backed Microsoft 365 groups.
- `scripts/03-Export-TeamOwnersMembers.ps1` exports owners, members, and ownership counts.
- `scripts/04-Find-TeamsWithoutOwners.ps1` finds orphaned Teams.
- `scripts/05-Find-GuestEnabledTeams.ps1` finds Teams with guest users.
- `scripts/06-Find-InactiveTeams.ps1` flags inactive candidates using available timestamps.
- `scripts/07-Export-TeamsPolicies.ps1` exports Teams policy posture where cmdlets are available.
- `scripts/08-Export-ExternalAccessSettings.ps1` exports external access and federation settings where available.
- `scripts/09-Export-GovernanceSummary.ps1` writes a high-level governance summary.

## Prerequisites

- PowerShell 7+
- Microsoft Graph PowerShell SDK
- MicrosoftTeams PowerShell module
- An account with read access to Microsoft 365 / Teams configuration and directory data

## Required Permissions

The sample configuration includes these Microsoft Graph delegated scopes:

- `Group.Read.All`
- `Directory.Read.All`
- `Team.ReadBasic.All`
- `TeamMember.Read.All`
- `Channel.ReadBasic.All`
- `User.Read.All`
- `AuditLog.Read.All`

See [docs/permissions.md](/C:/Users/trist/OneDrive/Automations/TeamsGovernanceToolkit/docs/permissions.md) for more detail.

## Getting Started

1. Copy `config/tenant.sample.json` to `config/tenant.json`.
2. Update the copied file with your tenant details and preferred thresholds.
3. Run `pwsh ./scripts/00-Install-Prereqs.ps1`.
4. Run `pwsh ./scripts/Invoke-TeamsGovernanceAudit.ps1`.

## Running Individual Reports

Each report can be run independently after connecting:

```powershell
pwsh ./scripts/01-Connect-Services.ps1
pwsh ./scripts/02-Export-TeamsInventory.ps1
pwsh ./scripts/03-Export-TeamOwnersMembers.ps1
```

Most report scripts accept `-OutputPath` so you can target a specific run folder.

## Safety Defaults

- Read-only reporting only
- No tenant modifications
- No AzureAD or MSOnline dependency
- Local exports only
- Graceful failure with manifest reporting in the orchestrator

## Known Limitations

- Teams inactivity is inferred from available metadata when richer activity APIs are not in scope.
- Some MicrosoftTeams policy and external access cmdlets vary by module version and role permissions.
- Archived team state is not consistently exposed through all read-only endpoints.

See [docs/known-limitations.md](/C:/Users/trist/OneDrive/Automations/TeamsGovernanceToolkit/docs/known-limitations.md) for details.

## Portfolio / Resume Summary

This project demonstrates secure-by-default PowerShell automation, Microsoft 365 reporting design, API-first data collection, resilient workload orchestration, and governance-focused documentation suitable for a public GitHub portfolio.
