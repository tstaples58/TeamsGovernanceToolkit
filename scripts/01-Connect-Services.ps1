[CmdletBinding()]
param(
    [string]$ConfigPath = 'config\tenant.json'
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\shared\TeamsGovernance.Common.ps1')

Import-TeamsGovernancePrereqs
$config = Get-TeamsGovernanceConfig -Path $ConfigPath
$graphContext = Connect-GraphFromConfig -Config $config
$teamsConnected = Connect-TeamsFromConfig -Config $config

[pscustomobject]@{
    GraphTenantId    = $graphContext.TenantId
    GraphAccount     = $graphContext.Account
    GraphScopes      = (@($graphContext.Scopes) -join ', ')
    TeamsConnected   = $teamsConnected
    ConnectedAt      = (Get-Date).ToString('s')
} | Format-List
