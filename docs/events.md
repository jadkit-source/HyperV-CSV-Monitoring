# Event Model

Default Event Log source:

```text
HyperVCSVMonitor
```

Default log:

```text
Application
```

## Event IDs

| Event ID | Level | Meaning |
|---|---|---|
| 4100 | Information | Healthy/recovery state |
| 4201 | Warning | CSV usage is at or above warning threshold |
| 4202 | Error | CSV usage is at or above critical threshold |
| 4301 | Error | Collector/configuration failure |

## Example Warning

```text
Cluster=HV-CLUSTER01
Node=HVNODE02
CSV=Cluster Virtual Disk (CSV01)
Path=C:\ClusterStorage\Volume1
Status=Warning
UsedPercent=84.7
FreeGB=784.3
TotalGB=5120.0
WarningPercent=80
CriticalPercent=90
```

## Central Monitoring

The central monitoring platform can alert on:

```text
Source = HyperVCSVMonitor
Event ID = 4201 or 4202
```

Recovery can be correlated using Event ID `4100`.
