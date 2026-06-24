[CmdletBinding()]
param(
    [string]$ConfigPath = 'config\tenant.json',
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\shared\TeamsGovernance.Common.ps1')

Import-TeamsGovernancePrereqs
$config = Get-TeamsGovernanceConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config | Out-Null

if (-not $OutputPath) {
    $OutputPath = New-AuditRunDirectory -Config $config
}

$inventoryPath = Join-Path $OutputPath 'teamsInventory.json'
if (Test-Path -LiteralPath $inventoryPath) {
    $teams = Get-Content -Raw -LiteralPath $inventoryPath | ConvertFrom-Json -Depth 10
}
else {
    $teams = & (Join-Path $PSScriptRoot '02-Export-TeamsInventory.ps1') -ConfigPath $ConfigPath -OutputPath $OutputPath
}

$owners = New-Object System.Collections.Generic.List[object]
$members = New-Object System.Collections.Generic.List[object]
$summary = New-Object System.Collections.Generic.List[object]

foreach ($team in @($teams)) {
    $ownerUri = "https://graph.microsoft.com/v1.0/groups/$($team.Id)/owners?`$select=id,displayName,userPrincipalName,mail"
    $memberUri = "https://graph.microsoft.com/v1.0/groups/$($team.Id)/members?`$select=id,displayName,userPrincipalName,mail,userType"

    $teamOwners = @(Get-GraphCollectionAll -Uri $ownerUri)
    $teamMembers = @(Get-GraphCollectionAll -Uri $memberUri)

    foreach ($owner in $teamOwners) {
        $owners.Add([pscustomobject]@{
            TeamId             = $team.Id
            TeamDisplayName    = $team.DisplayName
            OwnerId            = $owner.id
            OwnerDisplayName   = $owner.displayName
            OwnerUserPrincipal = $owner.userPrincipalName
            OwnerMail          = $owner.mail
        })
    }

    foreach ($member in $teamMembers) {
        $members.Add([pscustomobject]@{
            TeamId              = $team.Id
            TeamDisplayName     = $team.DisplayName
            MemberId            = $member.id
            MemberDisplayName   = $member.displayName
            MemberUserPrincipal = $member.userPrincipalName
            MemberMail          = $member.mail
            UserType            = $member.userType
        })
    }

    $summary.Add([pscustomobject]@{
        TeamId           = $team.Id
        TeamDisplayName  = $team.DisplayName
        Visibility       = $team.Visibility
        OwnerCount       = $teamOwners.Count
        MemberCount      = $teamMembers.Count
        ExcessiveOwners  = $teamOwners.Count -gt [int]$config.excessiveOwnerThreshold
    })
}

Write-CsvFile -InputObject $owners.ToArray() -Path (Join-Path $OutputPath 'teamOwners.csv')
Write-CsvFile -InputObject $members.ToArray() -Path (Join-Path $OutputPath 'teamMembers.csv')
Write-CsvFile -InputObject $summary.ToArray() -Path (Join-Path $OutputPath 'teamOwnershipSummary.csv')

$summary.ToArray()
