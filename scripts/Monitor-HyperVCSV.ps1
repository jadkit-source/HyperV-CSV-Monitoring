[CmdletBinding()]
param(
    [string]$ConfigPath = "C:\ProgramData\HyperVCSVMonitor\HyperVCSVMonitor.json",
    [string]$StatePath  = "C:\ProgramData\HyperVCSVMonitor\state.json"
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Write-MonitorEvent {
    param(
        [Parameter(Mandatory=$true)][int]$EventId,
        [Parameter(Mandatory=$true)][ValidateSet('Information','Warning','Error')][string]$EntryType,
        [Parameter(Mandatory=$true)][string]$Message,
        [Parameter(Mandatory=$true)]$Config
    )

    try {
        Write-EventLog -LogName $Config.EventLogName -Source $Config.EventSource -EventId $EventId -EntryType $EntryType -Message $Message
    }
    catch {
        # Do not allow Event Log write failure to affect cluster operations.
    }
}

function Get-StateKey {
    param([string]$ClusterName, [string]$CsvName)
    return "$ClusterName|$CsvName"
}

try {
    if (-not (Test-Path -LiteralPath $ConfigPath)) {
        throw "Configuration file not found: $ConfigPath"
    }

    $config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json

    Import-Module FailoverClusters -ErrorAction Stop

    $cluster = Get-Cluster -ErrorAction Stop
    $clusterName = $cluster.Name
    $localNode = $env:COMPUTERNAME

    $state = @{}
    if (Test-Path -LiteralPath $StatePath) {
        try {
            $rawState = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
            if ($rawState) {
                foreach ($property in $rawState.PSObject.Properties) {
                    $state[$property.Name] = $property.Value
                }
            }
        }
        catch {
            $state = @{}
        }
    }

    $nowUtc = [DateTime]::UtcNow
    $csvList = Get-ClusterSharedVolume -Cluster $clusterName

    foreach ($csv in $csvList) {
        $ownerName = [string]$csv.OwnerNode.Name

        # Every node runs the script, but only the owner node evaluates the CSV.
        if ($ownerName -ine $localNode) {
            continue
        }

        $info = $csv.SharedVolumeInfo | Select-Object -First 1
        if (-not $info -or -not $info.Partition) {
            continue
        }

        $sizeBytes = [double]$info.Partition.Size
        $freeBytes = [double]$info.Partition.FreeSpace

        if ($sizeBytes -le 0) {
            continue
        }

        $usedBytes = $sizeBytes - $freeBytes
        $usedPercent = [math]::Round(($usedBytes / $sizeBytes) * 100, 2)
        $totalGB = [math]::Round($sizeBytes / 1GB, 2)
        $freeGB = [math]::Round($freeBytes / 1GB, 2)
        $path = [string]$info.FriendlyVolumeName

        if ($usedPercent -ge [double]$config.CriticalPercent) {
            $status = 'Critical'
            $eventId = 4202
            $entryType = 'Error'
        }
        elseif ($usedPercent -ge [double]$config.WarningPercent) {
            $status = 'Warning'
            $eventId = 4201
            $entryType = 'Warning'
        }
        else {
            $status = 'Healthy'
            $eventId = 4100
            $entryType = 'Information'
        }

        $key = Get-StateKey -ClusterName $clusterName -CsvName $csv.Name
        $previous = $null
        if ($state.ContainsKey($key)) {
            $previous = $state[$key]
        }

        $shouldEmit = $false
        $recovery = $false

        if (-not $previous) {
            if ($status -ne 'Healthy' -or [bool]$config.EmitHealthyEvents) {
                $shouldEmit = $true
            }
        }
        elseif ([string]$previous.Status -ne $status) {
            $shouldEmit = $true
            if ($status -eq 'Healthy') {
                $recovery = $true
            }
        }
        elseif ($status -ne 'Healthy') {
            $lastAlertUtc = $null
            if ($previous.LastAlertUtc) {
                [DateTime]::TryParse([string]$previous.LastAlertUtc, [ref]$lastAlertUtc) | Out-Null
            }

            if (-not $lastAlertUtc -or $lastAlertUtc -eq [DateTime]::MinValue) {
                $shouldEmit = $true
            }
            elseif (($nowUtc - $lastAlertUtc.ToUniversalTime()).TotalMinutes -ge [double]$config.RepeatAlertMinutes) {
                $shouldEmit = $true
            }
        }
        elseif ([bool]$config.EmitHealthyEvents) {
            $shouldEmit = $true
        }

        $message = @(
            "Cluster=$clusterName",
            "Node=$localNode",
            "CSV=$($csv.Name)",
            "Path=$path",
            "Status=$status",
            "UsedPercent=$usedPercent",
            "FreeGB=$freeGB",
            "TotalGB=$totalGB",
            "WarningPercent=$($config.WarningPercent)",
            "CriticalPercent=$($config.CriticalPercent)"
        ) -join [Environment]::NewLine

        if ($recovery) {
            $message += [Environment]::NewLine + 'Message=CSV capacity returned to healthy state.'
        }

        if ($shouldEmit) {
            Write-MonitorEvent -EventId $eventId -EntryType $entryType -Message $message -Config $config
        }

        $lastAlert = $null
        if ($shouldEmit -and $status -ne 'Healthy') {
            $lastAlert = $nowUtc.ToString('o')
        }
        elseif ($previous -and $previous.LastAlertUtc -and $status -ne 'Healthy') {
            $lastAlert = [string]$previous.LastAlertUtc
        }

        $state[$key] = [pscustomobject]@{
            Status        = $status
            UsedPercent   = $usedPercent
            OwnerNode     = $localNode
            LastSeenUtc   = $nowUtc.ToString('o')
            LastAlertUtc  = $lastAlert
        }
    }

    # Save state atomically.
    $stateDirectory = Split-Path -Parent $StatePath
    if (-not (Test-Path -LiteralPath $stateDirectory)) {
        New-Item -Path $stateDirectory -ItemType Directory -Force | Out-Null
    }

    $tempState = "$StatePath.tmp"
    $state | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $tempState -Encoding UTF8
    Move-Item -LiteralPath $tempState -Destination $StatePath -Force
}
catch {
    try {
        $fallbackConfig = [pscustomobject]@{
            EventLogName = 'Application'
            EventSource  = 'HyperVCSVMonitor'
        }
        $msg = "Hyper-V CSV Capacity Monitor failed on $env:COMPUTERNAME.`r`n$($_.Exception.Message)"
        Write-MonitorEvent -EventId 4301 -EntryType Error -Message $msg -Config $fallbackConfig
    }
    catch {}

    exit 1
}
