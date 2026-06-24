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

$selectFields = 'id,displayName,visibility,mail,mailNickname,createdDateTime,renewedDateTime,description,resourceProvisioningOptions'
$uri = "https://graph.microsoft.com/v1.0/groups?`$filter=resourceProvisioningOptions/Any(x:x eq 'Team')&`$select=$selectFields"
$groups = Get-GraphCollectionAll -Uri $uri

$inventory = foreach ($group in $groups) {
    [pscustomobject]@{
        Id                          = $group.id
        DisplayName                 = $group.displayName
        Visibility                  = $group.visibility
        Mail                        = $group.mail
        MailNickname                = $group.mailNickname
        CreatedDateTime             = $group.createdDateTime
        RenewedDateTime             = $group.renewedDateTime
        Description                 = $group.description
        ResourceProvisioningOptions = (@($group.resourceProvisioningOptions) -join ';')
    }
}

Write-JsonFile -InputObject $inventory -Path (Join-Path $OutputPath 'teamsInventory.json')
Write-CsvFile -InputObject $inventory -Path (Join-Path $OutputPath 'teamsInventory.csv')

$inventory
