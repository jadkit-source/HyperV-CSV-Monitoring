[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [switch]$RemoveData,
    [string]$InstallPath = 'C:\ProgramData\HyperVCSVMonitor'
)

$ErrorActionPreference = 'Stop'
$taskName = 'Hyper-V CSV Capacity Monitor'

if ($PSCmdlet.ShouldProcess($taskName, 'Remove scheduled task')) {
    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task) {
        Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    }
}

if ($RemoveData -and (Test-Path $InstallPath)) {
    if ($PSCmdlet.ShouldProcess($InstallPath, 'Remove monitor files and state')) {
        Remove-Item -Path $InstallPath -Recurse -Force
    }
}

Write-Host 'Hyper-V CSV Capacity Monitor removed.'
