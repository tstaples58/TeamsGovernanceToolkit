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

$policyDefinitions = @(
    @{ Name = 'meetingPolicies'; Command = 'Get-CsTeamsMeetingPolicy' },
    @{ Name = 'messagingPolicies'; Command = 'Get-CsTeamsMessagingPolicy' },
    @{ Name = 'appPermissionPolicies'; Command = 'Get-CsTeamsAppPermissionPolicy' },
    @{ Name = 'appSetupPolicies'; Command = 'Get-CsTeamsAppSetupPolicy' },
    @{ Name = 'externalAccessPolicies'; Command = 'Get-CsExternalAccessPolicy' }
)

$results = New-Object System.Collections.Generic.List[object]

foreach ($policyDefinition in $policyDefinitions) {
    try {
        $records = & $policyDefinition.Command -ErrorAction Stop
        Write-JsonFile -InputObject @($records) -Path (Join-Path $OutputPath "$($policyDefinition.Name).json")

        $csvSafeRecords = @($records | ForEach-Object {
            $flattened = [ordered]@{}
            foreach ($property in $_.PSObject.Properties) {
                $value = $property.Value
                if ($value -is [System.Array]) {
                    $flattened[$property.Name] = $value -join ';'
                }
                elseif ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) {
                    $flattened[$property.Name] = ($value | Out-String).Trim()
                }
                else {
                    $flattened[$property.Name] = $value
                }
            }
            [pscustomobject]$flattened
        })

        if ($csvSafeRecords.Count -gt 0) {
            Write-CsvFile -InputObject $csvSafeRecords -Path (Join-Path $OutputPath "$($policyDefinition.Name).csv")
        }

        $results.Add([pscustomobject]@{
            PolicySet   = $policyDefinition.Name
            Command     = $policyDefinition.Command
            Status      = 'Success'
            RecordCount = @($records).Count
            Message     = $null
        })
    }
    catch {
        Write-Warning "Unable to export $($policyDefinition.Name) via $($policyDefinition.Command): $($_.Exception.Message)"
        $results.Add([pscustomobject]@{
            PolicySet   = $policyDefinition.Name
            Command     = $policyDefinition.Command
            Status      = 'Warning'
            RecordCount = 0
            Message     = $_.Exception.Message
        })
    }
}

Write-JsonFile -InputObject $results.ToArray() -Path (Join-Path $OutputPath 'teamsPolicies.exportStatus.json')
Write-CsvFile -InputObject $results.ToArray() -Path (Join-Path $OutputPath 'teamsPolicies.exportStatus.csv')

$results.ToArray()
