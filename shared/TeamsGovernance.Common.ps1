Set-StrictMode -Version Latest

function Get-TeamsGovernanceRoot {
    [CmdletBinding()]
    param()

    return [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
}

function Get-TeamsGovernanceConfig {
    [CmdletBinding()]
    param(
        [string]$Path
    )

    $root = Get-TeamsGovernanceRoot
    $resolvedPath = if ($Path) {
        if ([System.IO.Path]::IsPathRooted($Path)) {
            $Path
        }
        else {
            Join-Path $root $Path
        }
    }
    else {
        Join-Path $root 'config\tenant.json'
    }

    if (-not (Test-Path -LiteralPath $resolvedPath)) {
        throw "Configuration file not found: $resolvedPath. Copy config\tenant.sample.json to config\tenant.json first."
    }

    return Get-Content -Raw -LiteralPath $resolvedPath | ConvertFrom-Json -Depth 10
}

function Ensure-Module {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [switch]$InstallIfMissing
    )

    $module = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
    if ($module) {
        return $module
    }

    if (-not $InstallIfMissing) {
        throw "Required module '$Name' is not installed."
    }

    Write-Host "Installing module $Name for current user..."
    Install-Module -Name $Name -Scope CurrentUser -Repository PSGallery -Force -AllowClobber
    $module = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
    if (-not $module) {
        throw "Failed to install module '$Name'."
    }

    return $module
}

function Import-TeamsGovernancePrereqs {
    [CmdletBinding()]
    param(
        [switch]$InstallIfMissing
    )

    $modules = @(
        'Microsoft.Graph.Authentication',
        'Microsoft.Graph',
        'MicrosoftTeams'
    )

    foreach ($moduleName in $modules) {
        Ensure-Module -Name $moduleName -InstallIfMissing:$InstallIfMissing | Out-Null
        Import-Module $moduleName -ErrorAction Stop
    }
}

function Ensure-OutputDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        $null = New-Item -ItemType Directory -Path $Path -Force
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function New-AuditRunDirectory {
    [CmdletBinding()]
    param(
        [pscustomobject]$Config
    )

    $root = Get-TeamsGovernanceRoot
    $baseOutputPath = if ($Config.reportOutputPath) {
        if ([System.IO.Path]::IsPathRooted([string]$Config.reportOutputPath)) {
            [string]$Config.reportOutputPath
        }
        else {
            Join-Path $root ([string]$Config.reportOutputPath)
        }
    }
    else {
        Join-Path $root 'output'
    }

    $resolvedBasePath = Ensure-OutputDirectory -Path $baseOutputPath
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $runPath = Join-Path $resolvedBasePath $timestamp
    Ensure-OutputDirectory -Path $runPath | Out-Null
    return $runPath
}

function Write-JsonFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$InputObject,

        [Parameter(Mandatory)]
        [string]$Path
    )

    $directory = Split-Path -Parent $Path
    if ($directory) {
        Ensure-OutputDirectory -Path $directory | Out-Null
    }

    $json = $InputObject | ConvertTo-Json -Depth 20
    Set-Content -LiteralPath $Path -Value $json -Encoding utf8
}

function Write-CsvFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$InputObject,

        [Parameter(Mandatory)]
        [string]$Path
    )

    $directory = Split-Path -Parent $Path
    if ($directory) {
        Ensure-OutputDirectory -Path $directory | Out-Null
    }

    if (-not $InputObject -or $InputObject.Count -eq 0) {
        Set-Content -LiteralPath $Path -Value '' -Encoding utf8
        return
    }

    $InputObject | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding utf8
}

function Connect-GraphFromConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $scopes = @()
    if ($Config.graphScopes) {
        $scopes = @($Config.graphScopes)
    }

    if (-not $scopes -or $scopes.Count -eq 0) {
        throw 'No Graph scopes were configured.'
    }

    $context = Get-MgContext -ErrorAction SilentlyContinue
    if ($context -and (@($context.Scopes) | Sort-Object) -join ',' -eq ($scopes | Sort-Object) -join ',') {
        return $context
    }

    $connectParams = @{
        Scopes    = $scopes
        NoWelcome = $true
    }

    if ($Config.tenantId -and [string]$Config.tenantId -ne '<TENANT_ID>') {
        $connectParams['TenantId'] = [string]$Config.tenantId
    }

    Connect-MgGraph @connectParams | Out-Null
    return Get-MgContext
}

function Connect-TeamsFromConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    try {
        $null = Get-CsTenant -ErrorAction Stop
        return $true
    }
    catch {
        $connectParams = @{}
        if ($Config.tenantId -and [string]$Config.tenantId -ne '<TENANT_ID>') {
            $connectParams['TenantId'] = [string]$Config.tenantId
        }

        Connect-MicrosoftTeams @connectParams | Out-Null
        return $true
    }
}

function Invoke-GraphRequestJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Uri
    )

    return Invoke-MgGraphRequest -Method GET -Uri $Uri -OutputType PSObject
}

function Get-GraphCollectionAll {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Uri
    )

    $items = New-Object System.Collections.Generic.List[object]
    $nextUri = $Uri

    while ($nextUri) {
        $response = Invoke-GraphRequestJson -Uri $nextUri
        if ($response.value) {
            foreach ($item in $response.value) {
                $items.Add($item)
            }
        }
        elseif ($response) {
            $items.Add($response)
        }

        $nextUri = $response.'@odata.nextLink'
    }

    return $items.ToArray()
}

function Test-ConfiguredWorkload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [string]$WorkloadName
    )

    if (-not $Config.workloads) {
        return $true
    }

    return @($Config.workloads) -contains $WorkloadName
}

function Get-DaysSinceDateTime {
    [CmdletBinding()]
    param(
        [Nullable[datetime]]$DateTime
    )

    if (-not $DateTime) {
        return $null
    }

    return [math]::Round(((Get-Date) - $DateTime).TotalDays, 2)
}

function Resolve-TeamActivityState {
    [CmdletBinding()]
    param(
        [Nullable[datetime]]$RenewedDateTime,

        [Nullable[datetime]]$CreatedDateTime,

        [Parameter(Mandatory)]
        [int]$InactiveDays
    )

    $referenceDate = $null
    $referenceSource = $null
    $confidence = 'Low'

    if ($RenewedDateTime) {
        $referenceDate = $RenewedDateTime
        $referenceSource = 'renewedDateTime'
        $confidence = 'Medium'
    }
    elseif ($CreatedDateTime) {
        $referenceDate = $CreatedDateTime
        $referenceSource = 'createdDateTime'
        $confidence = 'Low'
    }

    if (-not $referenceDate) {
        return [pscustomobject]@{
            ReferenceDate   = $null
            ReferenceSource = $null
            DaysSince       = $null
            IsInactive      = $false
            Confidence      = 'Low'
            Reason          = 'No supported timestamp was available.'
        }
    }

    $daysSince = Get-DaysSinceDateTime -DateTime $referenceDate
    $isInactive = $daysSince -ge $InactiveDays

    return [pscustomobject]@{
        ReferenceDate   = $referenceDate
        ReferenceSource = $referenceSource
        DaysSince       = $daysSince
        IsInactive      = $isInactive
        Confidence      = $confidence
        Reason          = "Derived from $referenceSource."
    }
}
