---
name: clickhouse-realtime-review
description: Reviews a real-time ClickHouse table design end to end, from column types and ORDER BY to inserts, materialized views, joins and skip indexes, and returns the most fundamental fix first. Use when a ClickHouse table has slow queries, too many parts, expensive scans or stale rollups, or when reviewing a schema before production.
---

# ClickHouse real-time review

Work from the bottom up. A skip index cannot rescue a sorting key that does not match the queries, and a materialized view on a bad table doubles the problem.

## What to ask for

The `CREATE TABLE`, three to ten real queries with how often each runs, the insert pattern (rows per second, rows per insert, number of writers), and the latency and freshness targets.

Work with what you get, and state your assumptions. If you can run read-only queries, use [queries.sql](references/queries.sql). Otherwise give them to the user.

## Review in this order

Stop at the first layer with a serious problem and lead with it. Mention later layers briefly.

### 1. Sorting key

The most important choice, and it cannot be changed in place beyond adding new columns at the end. Changing it means a new table and a copy.

- Start with columns that most queries filter by equality, lowest cardinality first. Put time after them.
- A key that starts with a unique ID serves only lookups by that ID.
- If two important queries need different orders, use a projection, or a second table fed by a materialized view. Say what the extra writes and storage cost.
- Prove it with `EXPLAIN indexes = 1`: compare granules read with the total.

### 2. Partitioning

Partitions are for dropping old data, not for speed. Monthly suits most tables; daily suits short retention. A partition key with many values creates too many parts.

### 3. Types

- Remove `Nullable` where a default would mean the same. Keep it where "unknown" and "zero" differ.
- `LowCardinality(String)` for repeated strings, up to roughly ten thousand distinct values.
- Use the smallest integer that fits, `Decimal` for money, and only the time precision you need.
- Move fields that are filtered or grouped out of a JSON string into typed columns.

### 4. Inserts

Each insert creates at least one part per partition it touches, and merges must keep up.

- Batch in the client first: 10,000 to 100,000 rows per insert, about one insert per second per table.
- If there are many small writers that cannot batch, use `async_insert = 1` with `wait_for_async_insert = 1`. Turning the wait off hides failed inserts.
- Do not raise the parts limits to silence `TOO_MANY_PARTS`. It delays the failure and makes it worse.
- Plan for retries. Say how duplicates are removed or avoided.

### 5. Materialized views

- **Incremental:** runs on each insert. Right for fresh rollups of one table. It sees only new rows of the source table, so it needs a backfill, and changes to a joined table do not update it.
- **Refreshable:** reruns on a schedule. Right for joins and complex results that may be some minutes old.
- Store averages, percentiles and distinct counts as aggregate states, and combine them when reading. An average of averages is wrong.
- Every view adds work to each insert. Remove views that nothing reads.

### 6. Joins and skip indexes

- Join the smaller table on the right, and filter both sides first. For small lookups, use a dictionary.
- Denormalize only when the join is on a latency-critical path and the copied fields rarely change.
- A skip index helps when matching values are clustered together on disk. If they are spread evenly, it adds cost and skips nothing. Measure before keeping it.

## Avoid recommending

- `OPTIMIZE TABLE ... FINAL` as routine maintenance
- Frequent `ALTER TABLE ... UPDATE` or `DELETE` on a busy table
- `FINAL` without checking what it costs on the real query
- A cluster, when one larger server would do

## Output

```
MAIN PROBLEM: <layer and one sentence>
EVIDENCE: <what shows it; or "assumed", and how to check>
CHANGE: <SQL, complete enough to run on a test table>
COST: <migration, storage, insert load>
PROVE IT: <query to run before and after, and what should change>
THEN: <next issues, in order>
```

Changes to the sorting key or types need a migration: create a new table, copy, compare counts and sums, then swap with `EXCHANGE TABLES`. Say how writes that arrive during the copy are handled.
