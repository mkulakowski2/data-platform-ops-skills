-- Read-only readiness checks. Replace {schema}. Needs Postgres 13 or later.

-- name: settings
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('server_version', 'wal_level', 'max_replication_slots', 'max_wal_senders',
               'max_slot_wal_keep_size', 'wal_sender_timeout')
ORDER BY name;

-- name: tables
-- Row counts are estimates. Change counts are since statistics were last reset.
SELECT c.relname AS table_name,
       c.relkind = 'p' AS is_partitioned,
       c.reltuples::bigint AS estimated_rows,
       pg_total_relation_size(c.oid) AS total_bytes,
       s.n_tup_ins AS inserts,
       s.n_tup_upd AS updates,
       s.n_tup_del AS deletes
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_stat_user_tables s ON s.relid = c.oid
WHERE n.nspname = '{schema}' AND c.relkind IN ('r', 'p')
ORDER BY total_bytes DESC;

-- name: no_replica_identity
-- Tables whose updates and deletes cannot be replicated as they are now.
SELECT c.relname AS table_name,
       c.relreplident AS replica_identity
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = '{schema}'
  AND c.relkind IN ('r', 'p')
  AND (c.relreplident = 'n'
       OR (c.relreplident = 'd'
           AND NOT EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = c.oid AND i.indisprimary)))
ORDER BY c.relname;

-- name: large_value_columns
-- Columns that may be stored out of line. Unchanged values are left out of update events.
SELECT c.relname AS table_name, a.attname AS column_name, format_type(a.atttypid, a.atttypmod) AS column_type
FROM pg_attribute a
JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = '{schema}'
  AND c.relkind IN ('r', 'p')
  AND a.attnum > 0
  AND NOT a.attisdropped
  AND a.attstorage IN ('x', 'e')
ORDER BY c.relname, a.attnum;

-- name: types_to_map
-- Types that need an explicit decision.
SELECT table_name, column_name, data_type, udt_name, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_schema = '{schema}'
  AND ((data_type = 'numeric' AND numeric_precision IS NULL)
       OR data_type IN ('ARRAY', 'USER-DEFINED', 'json', 'jsonb', 'interval',
                        'timestamp without time zone', 'timestamp with time zone'))
ORDER BY table_name, ordinal_position;

-- name: wal_position
-- Run twice, an hour apart at a busy time. The difference is WAL per hour:
-- SELECT pg_wal_lsn_diff('<second>', '<first>');
SELECT now() AS measured_at, pg_current_wal_lsn() AS wal_position;
