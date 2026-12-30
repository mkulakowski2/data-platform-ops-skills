# Signals that mislead

## Postgres

| You see | It may mean | Check |
|---|---|---|
| Slot is active, retained WAL grows | The consumer is connected but not confirming, or a long transaction holds the slot back | `slots` twice, a minute apart: does `confirmed_flush_lsn` move? Then `long_transactions` |
| WAL grows, but the captured tables are quiet | Other databases on the server are writing, and this slot has nothing to confirm | Whether the capture tool sends heartbeats that write to the source |
| Slot is inactive | The consumer is down or cannot sign in | Consumer logs; `inactive_since` on Postgres 17+ |
| Updates arrive with empty large columns | Unchanged large (TOAST) values are not included in the change event | Whether the target overwrites the old value with the placeholder |

## Snowflake

| You see | It may mean | Check |
|---|---|---|
| Snowpipe Streaming offset advances, rows are missing | Committed does not mean inserted. The high-performance architecture supports only `ON_ERROR = CONTINUE`, so bad rows are skipped | `row_error_count` in `streaming_channel_errors`; the error table, if error logging is on |
| Dynamic tables show `UPSTREAM_FAILED` | A victim, not the cause | Rows with state `FAILED` in `dynamic_table_refreshes` |
| Dynamic table refreshes succeed, data is old | The tables that feed it are stale | `data_timestamp` against the newest event time in the base table |
| Tasks have no recent failures, and no recent successes | The task or its root is suspended | `SHOW TASKS`: the `state` column |
| Iceberg table is stale, but the external writer is healthy | Snowflake has not refreshed its metadata | `iceberg_refresh_status` |

## ClickHouse

| You see | It may mean | Check |
|---|---|---|
| Inserts slow down or fail with `TOO_MANY_PARTS` | Inserts are too small, or partitions too fine | `parts_pressure`, `insert_shape` |
| Raw table is current, rollup is behind | A materialized view failed, or it was added after the data arrived | `view_errors`, then compare totals |
| Replicas disagree | Replication is behind on one of them | `replica_health` |
| Counts are too high after a retry | Duplicates that have not merged yet | Compare `count()` with a distinct count of the key |

## Time

- Compare times in one time zone. A constant gap of a whole number of hours is usually a time zone error, not a delay.
- Event time and arrival time answer different questions. Late events make event-time freshness look bad while the pipeline is healthy.
