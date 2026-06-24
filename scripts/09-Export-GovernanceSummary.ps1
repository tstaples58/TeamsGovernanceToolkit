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
$ownershipPath = Join-Path $OutputPath 'teamOwnershipSummary.csv'
$guestTeamsPath = Join-Path $OutputPath 'guestEnabledTeams.csv'
$inactivePath = Join-Path $OutputPath 'inactiveTeamCandidates.csv'

if (-not (Test-Path -LiteralPath $inventoryPath)) {
    & (Join-Path $PSScriptRoot '02-Export-TeamsInventory.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}
if (-not (Test-Path -LiteralPath $ownershipPath)) {
    & (Join-Path $PSScriptRoot '03-Export-TeamOwnersMembers.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}
if (-not (Test-Path -LiteralPath $guestTeamsPath)) {
    & (Join-Path $PSScriptRoot '05-Find-GuestEnabledTeams.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}
if (-not (Test-Path -LiteralPath $inactivePath)) {
    & (Join-Path $PSScriptRoot '06-Find-InactiveTeams.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}

$inventory = @(Get-Content -Raw -LiteralPath $inventoryPath | ConvertFrom-Json -Depth 10)
$ownershipSummary = @(Import-Csv -LiteralPath $ownershipPath)
$guestTeams = if (Test-Path -LiteralPath $guestTeamsPath) { @(Import-Csv -LiteralPath $guestTeamsPath) } else { @() }
$inactiveTeams = if (Test-Path -LiteralPath $inactivePath) { @(Import-Csv -LiteralPath $inactivePath) } else { @() }

$archivedCount = @($inventory | Where-Object { $_.PSObject.Properties.Name -contains 'IsArchived' -and $_.IsArchived }).Count
$summary = [pscustomobject]@{
    GeneratedTimestamp         = (Get-Date).ToString('s')
    TotalTeams                 = $inventory.Count
    PublicTeams                = @($inventory | Where-Object { $_.Visibility -eq 'Public' }).Count
    PrivateTeams               = @($inventory | Where-Object { $_.Visibility -eq 'Private' }).Count
    ArchivedTeams              = $archivedCount
    TeamsWithZeroOwners        = @($ownershipSummary | Where-Object { [int]$_.OwnerCount -eq 0 }).Count
    TeamsWithGuestUsers        = $guestTeams.Count
    TeamsAboveOwnerThreshold   = @($ownershipSummary | Where-Object { $_.ExcessiveOwners -eq 'True' -or $_.ExcessiveOwners -eq $true }).Count
    InactiveCandidates         = $inactiveTeams.Count
    ExcessiveOwnerThreshold    = [int]$config.excessiveOwnerThreshold
}

$summaryCsv = foreach ($property in $summary.PSObject.Properties) {
    [pscustomobject]@{
        Key   = $property.Name
        Value = $property.Value
    }
}

Write-JsonFile -InputObject $summary -Path (Join-Path $OutputPath 'governanceSummary.json')
Write-CsvFile -InputObject @($summaryCsv) -Path (Join-Path $OutputPath 'governanceSummary.csv')

$summary
