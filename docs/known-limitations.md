# Known Limitations

## Inactivity Detection

The `06-Find-InactiveTeams.ps1` workload uses available timestamps such as `renewedDateTime` and `createdDateTime` as a proxy for inactivity. This is useful for triage, but it is not equivalent to verified user activity telemetry. Confidence is downgraded when the signal is weak.

## Archived Team Detection

Archived state is not uniformly available through the same read-only data paths used for the rest of this toolkit. The summary report records archived counts only when the field can be discovered.

## Teams Policy Coverage

The MicrosoftTeams module surface changes over time. Some policy types or tenant settings may be unavailable depending on installed module version, role permissions, or service-side rollout state.

## Public Portfolio Constraints

This repository intentionally avoids real tenant values, app registrations, secrets, and write operations so it can remain suitable for a public portfolio.
