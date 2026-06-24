[CmdletBinding()]
param(
    [string]$ConfigPath = 'config\tenant.json'
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\shared\TeamsGovernance.Common.ps1')

Import-TeamsGovernancePrereqs
$config = Get-TeamsGovernanceConfig -Path $ConfigPath
$runPath = New-AuditRunDirectory -Config $config

$workloads = @(
    @{ Name = 'TeamsInventory'; Script = '02-Export-TeamsInventory.ps1'; Requires = 'Graph' },
    @{ Name = 'OwnersMembers'; Script = '03-Export-TeamOwnersMembers.ps1'; Requires = 'Graph' },
    @{ Name = 'MissingOwners'; Script = '04-Find-TeamsWithoutOwners.ps1'; Requires = 'None' },
    @{ Name = 'GuestEnabledTeams'; Script = '05-Find-GuestEnabledTeams.ps1'; Requires = 'None' },
    @{ Name = 'InactiveTeams'; Script = '06-Find-InactiveTeams.ps1'; Requires = 'None' },
    @{ Name = 'TeamsPolicies'; Script = '07-Export-TeamsPolicies.ps1'; Requires = 'Teams' },
    @{ Name = 'ExternalAccess'; Script = '08-Export-ExternalAccessSettings.ps1'; Requires = 'Teams' },
    @{ Name = 'GovernanceSummary'; Script = '09-Export-GovernanceSummary.ps1'; Requires = 'None' }
)

$manifest = New-Object System.Collections.Generic.List[object]
$graphConnected = $false
$teamsConnected = $false

foreach ($workload in $workloads) {
    if (-not (Test-ConfiguredWorkload -Config $config -WorkloadName $workload.Name)) {
        $manifest.Add([pscustomobject]@{
            Workload    = $workload.Name
            Script      = $workload.Script
            Status      = 'Skipped'
            StartedAt   = $null
            FinishedAt  = $null
            OutputPath  = $runPath
            Message     = 'Workload disabled in configuration.'
        })
        continue
    }

    $startedAt = Get-Date
    $status = 'Success'
    $message = $null

    try {
        switch ($workload.Requires) {
            'Graph' {
                if (-not $graphConnected) {
                    Connect-GraphFromConfig -Config $config | Out-Null
                    $graphConnected = $true
                }
            }
            'Teams' {
                if (-not $teamsConnected) {
                    Connect-TeamsFromConfig -Config $config | Out-Null
                    $teamsConnected = $true
                }
            }
        }

        & (Join-Path $PSScriptRoot $workload.Script) -ConfigPath $ConfigPath -OutputPath $runPath | Out-Null
    }
    catch {
        $status = 'Failed'
        $message = $_.Exception.Message
        Write-Warning "Workload $($workload.Name) failed: $message"
    }

    $manifest.Add([pscustomobject]@{
        Workload    = $workload.Name
        Script      = $workload.Script
        Status      = $status
        StartedAt   = $startedAt.ToString('s')
        FinishedAt  = (Get-Date).ToString('s')
        OutputPath  = $runPath
        Message     = $message
    })
}

Write-JsonFile -InputObject $manifest.ToArray() -Path (Join-Path $runPath 'manifest.json')
Write-CsvFile -InputObject $manifest.ToArray() -Path (Join-Path $runPath 'manifest.csv')

[pscustomobject]@{
    OutputPath      = $runPath
    WorkloadCount   = $manifest.Count
    FailedWorkloads = @($manifest | Where-Object Status -eq 'Failed').Count
}
