-- Read-only checks for a Postgres CDC source.
-- Run on the primary: pg_current_wal_lsn() fails on a standby. Needs Postgres 13 or later.

-- name: slots
-- Run twice, a minute apart. confirmed_flush_lsn should move.
SELECT slot_name,
       plugin,
       database,
       active,
       wal_status,
       safe_wal_size,
       pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS retained_wal_bytes,
       pg_wal_lsn_diff(pg_current_wal_lsn(), confirmed_flush_lsn) AS unconfirmed_wal_bytes,
       confirmed_flush_lsn
FROM pg_replication_slots
WHERE slot_type = 'logical'
ORDER BY retained_wal_bytes DESC NULLS LAST;

-- name: long_transactions
-- An old open transaction can hold back every logical slot. Query text is left out on purpose.
SELECT pid,
       datname,
       application_name,
       state,
       xact_start,
       now() - xact_start AS transaction_age
FROM pg_stat_activity
WHERE xact_start IS NOT NULL
ORDER BY xact_start
LIMIT 10;

-- name: published_tables
-- Is the affected table still being captured?
SELECT pubname, schemaname, tablename
FROM pg_publication_tables
ORDER BY pubname, schemaname, tablename;
