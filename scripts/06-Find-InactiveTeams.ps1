[CmdletBinding()]
param(
    [string]$ConfigPath = 'config\tenant.json',
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\shared\TeamsGovernance.Common.ps1')

$config = Get-TeamsGovernanceConfig -Path $ConfigPath
if (-not $OutputPath) {
    $OutputPath = New-AuditRunDirectory -Config $config
}

$inventoryPath = Join-Path $OutputPath 'teamsInventory.json'
if (Test-Path -LiteralPath $inventoryPath) {
    $inventory = Get-Content -Raw -LiteralPath $inventoryPath | ConvertFrom-Json -Depth 10
}
else {
    $inventory = & (Join-Path $PSScriptRoot '02-Export-TeamsInventory.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath
}

$inactiveCandidates = foreach ($team in @($inventory)) {
    $created = $null
    $renewed = $null
    if ($team.CreatedDateTime) {
        $created = [datetime]$team.CreatedDateTime
    }
    if ($team.RenewedDateTime) {
        $renewed = [datetime]$team.RenewedDateTime
    }

    $activity = Resolve-TeamActivityState -RenewedDateTime $renewed -CreatedDateTime $created -InactiveDays ([int]$config.inactiveDays)
    if ($activity.IsInactive) {
        [pscustomobject]@{
            TeamId           = $team.Id
            TeamDisplayName  = $team.DisplayName
            Visibility       = $team.Visibility
            CreatedDateTime  = $team.CreatedDateTime
            RenewedDateTime  = $team.RenewedDateTime
            ReferenceSource  = $activity.ReferenceSource
            ReferenceDate    = $activity.ReferenceDate
            DaysSince        = $activity.DaysSince
            Confidence       = $activity.Confidence
            Reason           = $activity.Reason
        }
    }
}

Write-CsvFile -InputObject @($inactiveCandidates) -Path (Join-Path $OutputPath 'inactiveTeamCandidates.csv')

$inactiveCandidates
