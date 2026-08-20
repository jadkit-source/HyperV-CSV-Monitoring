# Hyper-V CSV Capacity Monitor

Lightweight monitoring for Hyper-V Cluster Shared Volumes (CSV) to detect capacity risk before storage exhaustion affects virtual machines.

## Problem

CSV capacity can become a cluster-wide operational risk. All cluster nodes can see the CSV, so a simple script on every node may create duplicate alerts.

## Solution

Run the monitor on every Hyper-V cluster node, but only the node that currently owns a CSV evaluates and alerts for that CSV.

```text
Hyper-V Cluster Nodes
        |
        | Scheduled Task / GPO
        v
CSV Capacity Monitor
        |
        +-- Check CSV owner
        +-- Measure used/free space
        +-- Apply warning/critical thresholds
        +-- Suppress duplicate alerts
        |
        v
Windows Event Log
        |
        v
Central Log Collector / Monitoring Platform
```

## Default Settings

- Collection interval: 15 minutes
- Warning threshold: 80% used
- Critical threshold: 90% used
- Repeat alert: every 60 minutes while still above threshold
- Event log: Application
- Event source: `HyperVCSVMonitor`

All values can be changed in `config/HyperVCSVMonitor.json`.

## Key Design Points

- Owner-node logic prevents duplicate alerts from every cluster node.
- Uses the Windows Failover Clustering module; no monitoring agent is required.
- Local state prevents repeated event spam.
- Windows Event Log makes integration with an existing central log collector simple.
- The monitor does not change CSV, cluster, VM, or storage configuration.

## Repository Structure

```text
HyperV-CSV-Capacity-Monitor/
├── config/
│   └── HyperVCSVMonitor.json
├── docs/
│   ├── architecture.md
│   ├── deployment.md
│   └── events.md
├── examples/
│   └── sample-events.txt
├── scripts/
│   ├── Monitor-HyperVCSV.ps1
│   ├── Install-HyperVCSVMonitor.ps1
│   └── Uninstall-HyperVCSVMonitor.ps1
├── CHANGELOG.md
├── LICENSE
└── README.md
```

## Pilot Installation

Run PowerShell as Administrator on one Hyper-V cluster node:

```powershell
.\scripts\Install-HyperVCSVMonitor.ps1
```

The scheduled task runs every 15 minutes. For a multi-node pilot, install it on every node in the selected cluster so CSV ownership changes remain covered.

## Manual Test

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\HyperVCSVMonitor\Monitor-HyperVCSV.ps1"
```

Check **Event Viewer > Windows Logs > Application** and filter by source:

```text
HyperVCSVMonitor
```

## Rollback

```powershell
.\scripts\Uninstall-HyperVCSVMonitor.ps1
```

Use `-RemoveData` to also remove local configuration and state files.

## Architecture Value

This project addresses a small but important resilience gap using a low-overhead, ownership-aware monitoring design. It separates local detection from central alerting and can scale across multiple Hyper-V clusters through GPO-based deployment.

## Important Note

This is a generic Windows infrastructure monitoring project for learning, experimentation, and architecture demonstration. Validate thresholds and operational impact in a pilot before wider production deployment.
