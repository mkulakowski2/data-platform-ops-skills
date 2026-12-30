# Plan: <source> to <target>

**Recommendation:** <one sentence>
**Blockers:** <what must be fixed first, or none>

## Requirements and assumptions

| Item | Value | Known or assumed |
|---|---|---|
| Freshness | | |
| Tables and total size | | |
| Changes per day | | |
| Deletes | | |
| Consumers | | |
| Privacy and retention | | |

## Source readiness

| Finding | Consequence | Fix | Owner |
|---|---|---|---|

## Path

<Chosen path and why. Alternatives and why not.>

## Tables

| Source table | Key | Raw table | Current table | Partitioning | Delete rule | Type decisions |
|---|---|---|---|---|---|---|

## Phases

| Phase | Done when | Rollback |
|---|---|---|
| Prepare source | | |
| Snapshot | | |
| Catch up | | |
| Parallel run | | |
| Cutover | | |
| Retire old path | | <no rollback after this> |

**Snapshot disk check:** WAL per hour × hours = <x>, against <y> free.

## Reconciliation

| Check | Tables | Must be |
|---|---|---|

## Operations

| Alert | Threshold | Runbook |
|---|---|---|

## Risks

## Not checked
