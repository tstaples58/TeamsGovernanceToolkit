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

$summaryPath = Join-Path $OutputPath 'teamOwnershipSummary.csv'
if (-not (Test-Path -LiteralPath $summaryPath)) {
    & (Join-Path $PSScriptRoot '03-Export-TeamOwnersMembers.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}

$ownershipSummary = Import-Csv -LiteralPath $summaryPath
$missingOwners = @($ownershipSummary | Where-Object { [int]$_.OwnerCount -eq 0 })
$summary = [pscustomobject]@{
    GeneratedAt         = (Get-Date).ToString('s')
    TotalTeamsReviewed  = @($ownershipSummary).Count
    TeamsWithoutOwners  = $missingOwners.Count
}

Write-CsvFile -InputObject $missingOwners -Path (Join-Path $OutputPath 'teamsWithoutOwners.csv')
Write-JsonFile -InputObject $summary -Path (Join-Path $OutputPath 'summary.json')

$missingOwners
