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

$membersPath = Join-Path $OutputPath 'teamMembers.csv'
if (-not (Test-Path -LiteralPath $membersPath)) {
    & (Join-Path $PSScriptRoot '03-Export-TeamOwnersMembers.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath | Out-Null
}

$members = Import-Csv -LiteralPath $membersPath
$guestMembers = @($members | Where-Object { $_.UserType -eq 'Guest' })
$guestEnabledTeams = @(
    $guestMembers |
        Group-Object TeamId, TeamDisplayName |
        ForEach-Object {
            $sample = $_.Group | Select-Object -First 1
            [pscustomobject]@{
                TeamId          = $sample.TeamId
                TeamDisplayName = $sample.TeamDisplayName
                GuestCount      = $_.Count
            }
        }
)

Write-CsvFile -InputObject $guestMembers -Path (Join-Path $OutputPath 'guestMembers.csv')
Write-CsvFile -InputObject $guestEnabledTeams -Path (Join-Path $OutputPath 'guestEnabledTeams.csv')

$guestEnabledTeams
