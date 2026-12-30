-- Read-only checks for the Snowflake side of a pipeline.
-- Replace {placeholders}. "live" queries are current. "lagging" ones can be hours behind.

-- name: landing_freshness
-- live. Newest event that has landed. Use a column that holds the source event time.
SELECT MAX({event_time_column}) AS newest_event,
       COUNT(*) AS rows_in_window
FROM {database}.{schema}.{table}
WHERE {event_time_column} >= DATEADD('hour', -{window_hours}, CURRENT_TIMESTAMP());

-- name: dynamic_table_refreshes
-- live, last 7 days. FAILED is a cause. UPSTREAM_FAILED is a consequence.
SELECT qualified_name,
       state,
       state_message,
       refresh_action,
       data_timestamp,
       DATEDIFF('second', data_timestamp, CURRENT_TIMESTAMP()) AS data_age_seconds,
       target_lag_sec,
       refresh_start_time,
       refresh_end_time
FROM TABLE({database}.INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
       DATA_TIMESTAMP_START => DATEADD('hour', -{window_hours}, CURRENT_TIMESTAMP()),
       NAME_PREFIX => '{database}.{schema}.',
       RESULT_LIMIT => 1000))
ORDER BY data_timestamp DESC;

-- name: task_runs
-- live, last 7 days. Includes runs that are executing or scheduled.
SELECT name,
       state,
       error_code,
       error_message,
       scheduled_time,
       completed_time,
       attempt_number
FROM TABLE({database}.INFORMATION_SCHEMA.TASK_HISTORY(
       SCHEDULED_TIME_RANGE_START => DATEADD('hour', -{window_hours}, CURRENT_TIMESTAMP()),
       RESULT_LIMIT => 1000))
ORDER BY scheduled_time DESC;

-- name: file_loads
-- live, last 14 days. COPY and file-based Snowpipe. Does not cover Snowpipe Streaming.
SELECT file_name,
       status,
       row_count,
       row_parsed,
       error_count,
       first_error_message,
       pipe_received_time,
       last_load_time
FROM TABLE({database}.INFORMATION_SCHEMA.COPY_HISTORY(
       TABLE_NAME => '{database}.{schema}.{table}',
       START_TIME => DATEADD('hour', -{window_hours}, CURRENT_TIMESTAMP())))
ORDER BY last_load_time DESC
LIMIT 200;

-- name: streaming_channels
-- live. Run twice: offset_token should move.
SHOW CHANNELS IN TABLE {database}.{schema}.{table};

-- name: streaming_channel_errors
-- lagging. Rejected rows. The error text is redacted.
SELECT channel_name,
       pipe_name,
       MAX(created_on) AS last_seen,
       SUM(rows_parsed) AS rows_parsed,
       SUM(rows_inserted) AS rows_inserted,
       SUM(row_error_count) AS rows_rejected,
       MAX(last_error_message) AS an_error_message
FROM snowflake.account_usage.snowpipe_streaming_channel_history
WHERE created_on >= DATEADD('hour', -{window_hours}, CURRENT_TIMESTAMP())
  AND table_database_name = '{database}'
  AND table_schema_name = '{schema}'
  AND table_name = '{table}'
GROUP BY channel_name, pipe_name
ORDER BY rows_rejected DESC
LIMIT 100;

-- name: iceberg_refresh_status
-- live. Externally managed Iceberg tables with automated refresh.
SELECT SYSTEM$AUTO_REFRESH_STATUS('{database}.{schema}.{table}') AS refresh_status;

-- name: openflow_errors
-- Near-live. If Openflow uses its own event table, replace snowflake.telemetry.events.
SELECT timestamp,
       TRY_PARSE_JSON(value):mdc:"openflow.runtime.id"::VARCHAR AS runtime_id,
       TRY_PARSE_JSON(value):loggerName::VARCHAR AS logger,
       TRY_PARSE_JSON(value):formattedMessage::VARCHAR AS message
FROM snowflake.telemetry.events
WHERE timestamp > DATEADD('hour', -{window_hours}, SYSDATE())
  AND record_type = 'LOG'
  AND record:severity_text = 'ERROR'
ORDER BY timestamp DESC
LIMIT 100;

-- name: openflow_throughput
-- Near-live. A connector that has gone quiet is missing from the newest buckets.
SELECT TIME_SLICE(timestamp, 5, 'MINUTE') AS bucket,
       record_attributes:"connector.name"::VARCHAR AS connector_name,
       SUM(value::NUMBER) AS bytes_sent
FROM snowflake.telemetry.events
WHERE timestamp > DATEADD('hour', -{window_hours}, SYSDATE())
  AND record_type = 'METRIC'
  AND record:metric:name = 'connector.bytes.sent'
GROUP BY bucket, connector_name
ORDER BY bucket DESC, connector_name
LIMIT 500;
