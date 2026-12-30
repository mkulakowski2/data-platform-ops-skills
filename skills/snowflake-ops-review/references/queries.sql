-- Read-only account review. Replace {window_days} (14 is a good start).
-- Every window ends at midnight today, because these views lag by up to 8 hours.

-- name: spend_by_service
SELECT service_type,
       ROUND(SUM(credits_used), 1) AS credits
FROM snowflake.account_usage.metering_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
GROUP BY service_type
ORDER BY credits DESC
LIMIT 50;

-- name: warehouse_cost
-- attributed_credits is NULL for Adaptive Warehouses, so idle is unknown there, not 100%.
SELECT warehouse_name,
       ROUND(SUM(credits_used_compute), 1) AS compute_credits,
       ROUND(SUM(credits_attributed_compute_queries), 1) AS attributed_credits,
       ROUND(SUM(credits_used_compute) - SUM(credits_attributed_compute_queries), 1) AS idle_credits,
       ROUND(100 * (SUM(credits_used_compute) - SUM(credits_attributed_compute_queries))
             / NULLIF(SUM(credits_used_compute), 0), 1) AS idle_percent,
       ROUND(SUM(credits_used_cloud_services), 1) AS cloud_services_credits
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
GROUP BY warehouse_name
ORDER BY compute_credits DESC
LIMIT 50;

-- name: warehouse_load
-- Averages hide peaks, so this also counts the five-minute intervals that queued.
SELECT warehouse_name,
       ROUND(AVG(avg_running), 2) AS average_running,
       ROUND(AVG(avg_queued_load), 2) AS average_queued,
       ROUND(MAX(avg_queued_load), 2) AS worst_queued,
       COUNT_IF(avg_queued_load > 0) AS intervals_queued,
       COUNT(*) AS intervals
FROM snowflake.account_usage.warehouse_load_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
GROUP BY warehouse_name
ORDER BY intervals_queued DESC
LIMIT 50;

-- name: memory_spill
SELECT warehouse_name,
       warehouse_size,
       query_parameterized_hash,
       COUNT(*) AS runs,
       ROUND(SUM(bytes_spilled_to_remote_storage) / POWER(1024, 3), 1) AS remote_spill_gb,
       ROUND(AVG(total_elapsed_time) / 1000, 1) AS average_seconds,
       MAX(query_id) AS example_query_id
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
  AND bytes_spilled_to_remote_storage > 0
GROUP BY warehouse_name, warehouse_size, query_parameterized_hash
ORDER BY remote_spill_gb DESC
LIMIT 25;

-- name: expensive_patterns
-- Excludes idle time, and queries of about 100 ms or less.
SELECT query_parameterized_hash,
       warehouse_name,
       COUNT(*) AS runs,
       ROUND(SUM(credits_attributed_compute), 2) AS total_credits,
       ROUND(SUM(credits_attributed_compute) / COUNT(*), 5) AS credits_per_run,
       COUNT(DISTINCT user_name) AS users,
       MAX(query_id) AS example_query_id
FROM snowflake.account_usage.query_attribution_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
GROUP BY query_parameterized_hash, warehouse_name
ORDER BY total_credits DESC
LIMIT 25;

-- name: task_failures
SELECT database_name,
       schema_name,
       name AS task_name,
       COUNT_IF(state = 'FAILED') AS failed,
       COUNT_IF(state = 'SUCCEEDED') AS succeeded,
       MAX(IFF(state = 'SUCCEEDED', completed_time, NULL)) AS last_success,
       MAX(IFF(state = 'FAILED', error_code, NULL)) AS an_error_code,
       MAX(IFF(state = 'FAILED', LEFT(error_message, 300), NULL)) AS an_error_message
FROM snowflake.account_usage.task_history
WHERE scheduled_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND scheduled_time < CURRENT_DATE()
GROUP BY database_name, schema_name, task_name
HAVING failed > 0
ORDER BY failed DESC
LIMIT 50;

-- name: dynamic_table_health
SELECT database_name,
       schema_name,
       name AS dynamic_table_name,
       COUNT_IF(state = 'FAILED') AS failed,
       COUNT_IF(state = 'UPSTREAM_FAILED') AS upstream_failed,
       COUNT_IF(refresh_action IN ('FULL', 'REINITIALIZE')) AS full_refreshes,
       COUNT_IF(refresh_action IN ('INCREMENTAL', 'CUSTOM_INCREMENTAL')) AS incremental_refreshes,
       COUNT_IF(refresh_end_time > completion_target) AS finished_late,
       MAX(IFF(state = 'FAILED', LEFT(state_message, 300), NULL)) AS an_error_message
FROM snowflake.account_usage.dynamic_table_refresh_history
WHERE data_timestamp >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND data_timestamp < CURRENT_DATE()
GROUP BY database_name, schema_name, dynamic_table_name
ORDER BY failed DESC, full_refreshes DESC
LIMIT 50;

-- name: iceberg_compaction
-- Leaves out externally managed tables, except those managed by Open Catalog.
SELECT database_name,
       schema_name,
       table_name,
       ROUND(SUM(credits_used), 3) AS credits,
       SUM(num_bytes_scanned) AS bytes_scanned,
       SUM(num_rows_written) AS rows_compacted
FROM snowflake.account_usage.iceberg_storage_optimization_history
WHERE start_time >= DATEADD('day', -{window_days}, CURRENT_DATE())
  AND start_time < CURRENT_DATE()
GROUP BY database_name, schema_name, table_name
ORDER BY credits DESC
LIMIT 50;
