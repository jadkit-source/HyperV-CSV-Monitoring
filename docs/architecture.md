# Architecture

## Goal

Detect Hyper-V CSV capacity risk early while avoiding duplicate alerts across cluster nodes.

## Design

```text
                 Hyper-V Failover Cluster

      Node01          Node02          Node03
        |               |               |
        +------- Scheduled Monitor -----+
                        |
                 Get-ClusterSharedVolume
                        |
                 Check OwnerNode
                        |
             Only owner evaluates CSV
                        |
               Used / Free / % Used
                        |
             Threshold + state logic
                        |
               Windows Event Log
                        |
                Central Collector
                        |
                Alert / Dashboard
```

## Why Owner-Node Logic

A Cluster Shared Volume is visible from every node in a Failover Cluster. If every node independently alerts on the same CSV, one capacity issue can generate multiple identical alerts.

The monitor therefore checks `OwnerNode` and processes only CSVs owned by the local node.

Example:

```text
CSV01 owner = Node02

Node01 -> skip
Node02 -> evaluate and alert
Node03 -> skip
```

If CSV ownership moves to another node, the next scheduled run automatically follows the new owner.

## Components

### 1. Scheduled Monitor

A PowerShell script runs locally on each cluster node at a configurable interval.

### 2. Failover Clustering API

The script uses the native `FailoverClusters` PowerShell module to retrieve:

- CSV name
- owner node
- mount path
- total size
- free space

### 3. Threshold Engine

Default thresholds in this reconstructed version are:

```text
Healthy   < 80% used
Warning   >= 80% used
Critical  >= 90% used
```

Thresholds are configuration values and should be adjusted to the environment's capacity policy.

### 4. Local State

A small JSON state file records the previous status and alert time for each CSV.

This allows the monitor to:

- alert when status changes
- avoid writing the same event every 15 minutes
- repeat an unresolved warning/critical event after a configurable period
- generate a recovery event when capacity returns below the warning threshold

### 5. Windows Event Log

The monitor writes structured messages to the Windows Application log using source `HyperVCSVMonitor`.

This keeps the local collector simple and allows the existing monitoring/logging platform to perform central alerting and dashboarding.

## Deployment Model

### Pilot

Install on every node of one selected Hyper-V cluster.

### Scale-Out

Use Group Policy or the organization's software deployment platform to:

1. copy the monitor and config files to each Hyper-V node
2. create the scheduled task
3. create the Event Log source
4. forward matching events to the central monitoring platform

## Failure Isolation

The monitor is read-only against cluster and storage configuration.

If it fails:

- VMs continue running
- CSV ownership is unchanged
- cluster configuration is unchanged
- storage configuration is unchanged
- only monitoring visibility is affected

## Key Tradeoff

A 15-minute interval is intentionally lightweight for capacity monitoring. CSV capacity normally changes much more slowly than CPU or application performance metrics. Environments with very rapid storage growth can use a shorter interval.
