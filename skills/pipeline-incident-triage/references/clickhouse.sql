-- Read-only checks for a ClickHouse landing table.
-- Parameters use ClickHouse syntax: clickhouse-client --param_database=... --param_table=...
-- On a cluster, wrap system tables: clusterAllReplicas('default', system.parts)

-- name: parts_pressure
-- Inserts are slowed, then refused, as a partition nears these limits. A table can override them.
SELECT partition,
       count() AS active_parts,
       sum(rows) AS total_rows,
       round(avg(rows)) AS avg_rows_per_part,
       (SELECT toUInt64(value) FROM system.merge_tree_settings WHERE name = 'parts_to_delay_insert') AS default_delay_at,
       (SELECT toUInt64(value) FROM system.merge_tree_settings WHERE name = 'parts_to_throw_insert') AS default_refuse_at
FROM system.parts
WHERE active AND database = {database:String} AND table = {table:String}
GROUP BY partition
ORDER BY active_parts DESC
LIMIT 20;

-- name: insert_shape
-- Many inserts with few rows each is the usual cause of too many parts.
SELECT toStartOfMinute(event_time) AS minute,
       countIf(type = 'QueryFinish') AS inserts,
       countIf(type LIKE 'Exception%') AS failed,
       round(avgIf(written_rows, type = 'QueryFinish')) AS avg_rows_per_insert,
       anyIf(exception, exception != '') AS an_error
FROM system.query_log
WHERE event_time > now() - INTERVAL 1 HOUR
  AND query_kind = 'Insert'
  AND type != 'QueryStart'
  AND has(tables, concat({database:String}, '.', {table:String}))
GROUP BY minute
ORDER BY minute DESC
LIMIT 60;

-- name: view_errors
-- Materialized views that failed in the last hour.
SELECT view_name,
       count() AS failures,
       max(event_time) AS last_failure,
       any(exception) AS an_error
FROM system.query_views_log
WHERE event_time > now() - INTERVAL 1 HOUR AND exception != ''
GROUP BY view_name
ORDER BY failures DESC
LIMIT 20;

-- name: replica_health
-- Empty on a single node, and on engines that do not use a replication queue.
SELECT replica_name, is_readonly, absolute_delay, queue_size, active_replicas, total_replicas, last_queue_update_exception
FROM system.replicas
WHERE database = {database:String} AND table = {table:String};

-- name: stuck_mutations
SELECT mutation_id, command, create_time, parts_to_do, latest_fail_time, latest_fail_reason
FROM system.mutations
WHERE NOT is_done AND database = {database:String} AND table = {table:String}
ORDER BY create_time
LIMIT 20;
