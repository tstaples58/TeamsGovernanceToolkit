# AGENTS.md

## Repository Guardrails

- This is a read-only Teams governance audit repository.
- Do not create scripts that modify Teams, owners, members, policies, guest settings, or tenant configuration.
- Keep all exports local to the repository output structure.
- Keep sample configuration generic and free of real tenant identifiers, domains, and secrets.
- Prefer graceful failure, warnings, and manifest reporting over hard stops when a single workload cannot complete.

## Implementation Preferences

- Use PowerShell 7-compatible syntax.
- Prefer Microsoft Graph for Teams and group inventory data.
- Use the MicrosoftTeams module where Graph does not expose the needed configuration surface cleanly.
- Export both JSON and CSV where practical for downstream analysis.
