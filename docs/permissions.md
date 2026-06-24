# Required Permissions

This toolkit is designed for delegated, read-only auditing.

## Microsoft Graph Scopes

- `Group.Read.All` for Teams-backed Microsoft 365 groups
- `Directory.Read.All` for directory objects and ownership lookups
- `Team.ReadBasic.All` for basic team metadata
- `TeamMember.Read.All` for team membership details
- `Channel.ReadBasic.All` for optional future channel expansion
- `User.Read.All` for resolving user details
- `AuditLog.Read.All` for future enrichment scenarios where sign-in or audit correlations are added

## Microsoft Teams Role Considerations

Some MicrosoftTeams policy and external access cmdlets require elevated read access through Teams administrator roles or similarly scoped administrative permissions.

## Notes

- Least privilege should be used wherever possible.
- If a cmdlet or endpoint is unavailable, the toolkit should warn and continue rather than attempting alternate write-capable paths.
