# Deployment

## Requirements

- Windows Server with Failover Clustering
- Hyper-V cluster node
- `FailoverClusters` PowerShell module
- Local administrator rights for installation
- PowerShell 5.1 or later

## Pilot Deployment

For a meaningful pilot, install the monitor on every node in one selected Hyper-V cluster. Owner-node logic ensures only one node alerts for each CSV.

### Install

Copy the repository to a node and run:

```powershell
.\scripts\Install-HyperVCSVMonitor.ps1
```

The installer creates:

```text
C:\ProgramData\HyperVCSVMonitor\
├── Monitor-HyperVCSV.ps1
├── HyperVCSVMonitor.json
└── state.json   (created after first successful run)
```

It also creates a Scheduled Task named:

```text
Hyper-V CSV Capacity Monitor
```

### Verify

Run the collector manually:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\HyperVCSVMonitor\Monitor-HyperVCSV.ps1"
```

Then check:

```text
Event Viewer
  > Windows Logs
    > Application
```

Filter by source:

```text
HyperVCSVMonitor
```

### Pilot Validation

Confirm:

- only locally owned CSVs are evaluated
- warning/critical thresholds are correct
- duplicate events are suppressed
- ownership movement is handled correctly
- recovery events are generated
- collector runtime is short
- no impact to VM or cluster operations is observed

## GPO Deployment

For wider deployment, GPO can be used to distribute files and create the scheduled task.

Suggested approach:

1. Computer Configuration startup or file preference copies the script/config to `C:\ProgramData\HyperVCSVMonitor`.
2. Group Policy Preferences creates a Scheduled Task running as `SYSTEM`.
3. The task runs every 15 minutes.
4. Windows Event Forwarding or the existing monitoring agent collects `HyperVCSVMonitor` events centrally.

## Rollback

Run:

```powershell
.\scripts\Uninstall-HyperVCSVMonitor.ps1
```

To remove local files and state as well:

```powershell
.\scripts\Uninstall-HyperVCSVMonitor.ps1 -RemoveData
```

Removing the monitor does not modify Hyper-V, CSV, or Failover Cluster configuration.
