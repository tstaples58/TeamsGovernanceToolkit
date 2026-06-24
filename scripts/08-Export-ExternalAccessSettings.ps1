[CmdletBinding()]
param(
    [string]$ConfigPath = 'config\tenant.json',
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\shared\TeamsGovernance.Common.ps1')

Import-TeamsGovernancePrereqs
$config = Get-TeamsGovernanceConfig -Path $ConfigPath
Connect-TeamsFromConfig -Config $config | Out-Null

if (-not $OutputPath) {
    $OutputPath = New-AuditRunDirectory -Config $config
}

$settingDefinitions = @(
    @{ Name = 'csTenantFederationConfiguration'; Command = 'Get-CsTenantFederationConfiguration' },
    @{ Name = 'csExternalAccessPolicyGlobal'; Command = 'Get-CsExternalAccessPolicy'; Arguments = @{ Identity = 'Global' } },
    @{ Name = 'csTeamsClientConfiguration'; Command = 'Get-CsTeamsClientConfiguration' }
)

$exports = New-Object System.Collections.Generic.List[object]

foreach ($settingDefinition in $settingDefinitions) {
    try {
        $arguments = @{}
        if ($settingDefinition.ContainsKey('Arguments')) {
            $arguments = $settingDefinition.Arguments
        }

        $records = & $settingDefinition.Command @arguments -ErrorAction Stop
        Write-JsonFile -InputObject @($records) -Path (Join-Path $OutputPath "$($settingDefinition.Name).json")

        $exports.Add([pscustomobject]@{
            SettingName = $settingDefinition.Name
            Command     = $settingDefinition.Command
            Status      = 'Success'
            RecordCount = @($records).Count
            Message     = $null
        })
    }
    catch {
        Write-Warning "Unable to export $($settingDefinition.Name) via $($settingDefinition.Command): $($_.Exception.Message)"
        $exports.Add([pscustomobject]@{
            SettingName = $settingDefinition.Name
            Command     = $settingDefinition.Command
            Status      = 'Warning'
            RecordCount = 0
            Message     = $_.Exception.Message
        })
    }
}

Write-JsonFile -InputObject $exports.ToArray() -Path (Join-Path $OutputPath 'externalAccessSettings.status.json')
Write-CsvFile -InputObject $exports.ToArray() -Path (Join-Path $OutputPath 'externalAccessSettings.status.csv')

$exports.ToArray()
