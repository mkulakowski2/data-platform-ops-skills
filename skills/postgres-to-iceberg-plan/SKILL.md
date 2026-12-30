---
name: postgres-to-iceberg-plan
description: Plans a pipeline from Postgres to Apache Iceberg, and on to Snowflake or other engines, covering source readiness, change data capture, snapshot and cutover, table design, reconciliation, rollback and runbooks. Use when designing, reviewing or replacing Postgres CDC into a lakehouse, or when asked how to move operational Postgres tables to Iceberg.
---

# Postgres to Iceberg plan

The risky parts are rarely the ones in the architecture diagram. They are tables that cannot replicate updates, a snapshot that outlives the source's disk, and a cutover nobody can prove was correct.

## 1. Ask whether CDC is needed

Get the freshness target and the table list. If you have neither, ask once.

If an hour or more is acceptable, tables are small, and deletes are rare or marked with a flag, a scheduled export is simpler and cheaper. Say so. CDC earns its cost when you need minutes, every intermediate change, or real deletes.

Also check whether Iceberg is needed. If only one engine will read the data, its native tables may be simpler.

## 2. Check the source

Give the user [source-readiness.sql](references/source-readiness.sql), or run it if you have read access. Turn the results into a table of what blocks the plan:

| Finding | Consequence |
|---|---|
| `wal_level` is not `logical` | Needs a change and a restart. Schedule it |
| `max_slot_wal_keep_size` is `-1` | A stalled consumer can fill the source disk |
| `max_slot_wal_keep_size` is set | The disk is safe, but a long stall invalidates the slot and forces a new snapshot. Size it for your longest outage |
| Tables in `no_replica_identity` | Once published for updates, `UPDATE` and `DELETE` on them fail **at the source**, or cannot be replicated. Fix first |
| Large (TOAST) columns | Unchanged values are not sent with an update. The merge must keep the old value |
| Partitioned tables | Decide whether changes are published under the parent or each partition |
| Reading from a standby | Needs Postgres 16+. Test slot creation and failover |

Never recommend `REPLICA IDENTITY FULL` for every table. It writes whole old rows to the WAL. Use it only where there is no usable key.

## 3. Choose the path

Compare at most three, and recommend one.

| Path | Fits | Watch for |
|---|---|---|
| Managed connector into the target platform | Small team, one main platform | Which tables and types it supports, how deletes appear, cost, and how to leave |
| Log-based capture → Kafka → Iceberg | Several consumers, replay needed, Kafka already run | Most parts to operate. Small files |
| Stream processor straight to Iceberg | Low latency, transformations in flight | Delete method: Flink upserts write equality deletes, which some engines, including Snowflake, cannot read |
| Scheduled export | Relaxed freshness | Misses deletes and intermediate states |

**Default table design:** append every change to a raw change table, then merge into a current-state table on a schedule. The raw table makes merges repeatable and gives you something to audit. It also holds every old value, so give it a retention period and the same privacy controls as the source.

## 4. Design the tables

- **Order changes by log position**, not by timestamp. Clocks tie and drift; the log sequence number does not. Within one transaction, use the connector's event order as a tiebreaker.
- **Merge idempotently.** Delivery is usually at least once. Reduce each batch to the latest change per key, and ignore changes older than the row already stored.
- **Partition by how it is queried**, and coarsely. Do not partition the current-state table by a column that changes, or updates move rows between partitions.
- **Commit less often than you can.** Each commit adds files and a snapshot. Match it to the freshness target.
- **Map types explicitly:** `numeric` without precision, `timestamp` with and without time zone, `jsonb`, arrays, enums, infinity dates.
- **Decide what a delete means:** remove the row, or mark it. Privacy deletion must also reach the raw table and old snapshots.

If more than one engine will read the tables, use `iceberg-decision-record`.

## 5. Plan snapshot, catch-up and cutover

1. Create the slot **before** the snapshot, so no change falls between them.
2. Estimate the WAL that will build up while the snapshot runs: WAL per hour × snapshot hours. Compare it with free disk. If it is close, snapshot in groups of tables.
3. Let it catch up, then run in parallel with the old path.
4. Reconcile (below) until it passes for an agreed period.
5. Switch consumers one at a time. Keep the old path until the rollback window ends.

Say exactly what rollback means at each step, and when it stops being possible.

## 6. Reconcile

Row counts alone miss wrong values. For each table compare, up to a common log position or a closed time window:

- count, and count by day
- sum of an important numeric column
- a hash over key columns for a sample, and for the most recently updated rows
- deletes: keys in the target that no longer exist in the source

Set the acceptance rule before running it.

## 7. Prepare operations

At minimum: alerts on retained WAL, end-to-end freshness, merge failures and rejected rows; and runbooks for a stalled slot, a lost slot, a schema change, a bad merge and a full resync. For low-traffic databases, add a heartbeat, or WAL can build up while nothing is wrong.

## Output

Fill in [plan.md](assets/plan.md). List every assumption. Mark anything you could not check, and put blockers first.
