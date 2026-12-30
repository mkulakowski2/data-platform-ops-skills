-- Read-only review queries.
-- Parameters use ClickHouse syntax: clickhouse-client --param_database=... --param_table=...
-- On a cluster, wrap system tables: clusterAllReplicas('default', system.query_log)

-- name: table_design
SELECT engine, partition_key, sorting_key, primary_key, total_rows, total_bytes, active_parts
FROM system.tables
WHERE database = {database:String} AND name = {table:String};

-- name: columns
-- Largest first. Look for Nullable, wide strings and poor compression.
SELECT name,
       type,
       is_in_sorting_key,
       formatReadableSize(data_compressed_bytes) AS compressed,
       round(data_uncompressed_bytes / nullIf(data_compressed_bytes, 0), 1) AS ratio
FROM system.columns
WHERE database = {database:String} AND table = {table:String}
ORDER BY data_compressed_bytes DESC;

-- name: parts
SELECT partition,
       count() AS active_parts,
       sum(rows) AS total_rows,
       round(avg(rows)) AS avg_rows_per_part
FROM system.parts
WHERE active AND database = {database:String} AND table = {table:String}
GROUP BY partition
ORDER BY active_parts DESC
LIMIT 20;

-- name: query_patterns
-- Queries on this table, by total time. A read_percent near 100 means the sorting key is not helping.
SELECT normalized_query_hash,
       count() AS runs,
       round(quantile(0.5)(query_duration_ms)) AS median_ms,
       round(quantile(0.95)(query_duration_ms)) AS p95_ms,
       sum(query_duration_ms) AS total_ms,
       round(avg(read_rows)) AS avg_rows_read,
       round(100 * avg(read_rows) / nullIf((SELECT total_rows FROM system.tables
             WHERE database = {database:String} AND name = {table:String}), 0), 1) AS read_percent,
       any(normalizeQuery(query)) AS example
FROM system.query_log
WHERE event_time > now() - INTERVAL 1 DAY
  AND type = 'QueryFinish'
  AND query_kind = 'Select'
  AND has(tables, concat({database:String}, '.', {table:String}))
GROUP BY normalized_query_hash
ORDER BY total_ms DESC
LIMIT 20;

-- name: insert_pattern
SELECT count() AS inserts,
       round(quantile(0.5)(written_rows)) AS median_rows_per_insert,
       round(count() / nullIf(dateDiff('second', min(event_time), max(event_time)), 0), 2) AS inserts_per_second
FROM system.query_log
WHERE event_time > now() - INTERVAL 1 DAY
  AND type = 'QueryFinish'
  AND query_kind = 'Insert'
  AND has(tables, concat({database:String}, '.', {table:String}));

-- name: refreshable_views
SELECT database, view, status, last_success_time, next_refresh_time, exception
FROM system.view_refreshes
ORDER BY last_success_time
LIMIT 50;
