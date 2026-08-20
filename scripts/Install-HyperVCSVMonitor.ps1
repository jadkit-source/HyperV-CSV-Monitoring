[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [int]$IntervalMinutes = 15,
    [string]$InstallPath = 'C:\ProgramData\HyperVCSVMonitor'
)

$ErrorActionPreference = 'Stop'

if ($IntervalMinutes -lt 1) {
    throw 'IntervalMinutes must be at least 1.'
}

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptRoot

$sourceMonitor = Join-Path $scriptRoot 'Monitor-HyperVCSV.ps1'
$sourceConfig = Join-Path $repoRoot 'config\HyperVCSVMonitor.json'

if (-not (Test-Path $sourceMonitor)) { throw "Missing $sourceMonitor" }
if (-not (Test-Path $sourceConfig)) { throw "Missing $sourceConfig" }

if ($PSCmdlet.ShouldProcess($InstallPath, 'Install Hyper-V CSV Capacity Monitor')) {
    New-Item -Path $InstallPath -ItemType Directory -Force | Out-Null
    Copy-Item $sourceMonitor (Join-Path $InstallPath 'Monitor-HyperVCSV.ps1') -Force
    Copy-Item $sourceConfig (Join-Path $InstallPath 'HyperVCSVMonitor.json') -Force

    $eventSource = 'HyperVCSVMonitor'
    if (-not [System.Diagnostics.EventLog]::SourceExists($eventSource)) {
        New-EventLog -LogName Application -Source $eventSource
    }

    $taskName = 'Hyper-V CSV Capacity Monitor'
    $taskScript = Join-Path $InstallPath 'Monitor-HyperVCSV.ps1'

    $action = New-ScheduledTaskAction -Execute 'PowerShell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$taskScript`""
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes $IntervalMinutes)
    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -StartWhenAvailable

    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null

    Write-Host "Installed: $taskName"
    Write-Host "Interval: $IntervalMinutes minutes"
    Write-Host "Path: $InstallPath"
}
