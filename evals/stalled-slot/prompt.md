---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

Our orders dashboard in Snowflake is stale and people are asking. It is 14:20 UTC. Path: Postgres → Openflow CDC connector → RAW.ORDERS → three dynamic tables → dashboard. The connector says RUNNING. We restarted nothing and deployed nothing today. What is wrong, and what do we do now?

Here is what I collected. I have no more access until someone wakes up our DBA.

pg_replication_slots, two readings a minute apart:

| time | slot_name | active | wal_status | safe_wal_size | retained_wal_bytes | confirmed_flush_lsn |
|---|---|---|---|---|---|---|
| 14:15 | openflow_orders | t | unreserved | -1288490188 | 214748364800 | 5A/1F0032C8 |
| 14:16 | openflow_orders | t | unreserved | -1503238553 | 215822106624 | 5A/1F0032C8 |

pg_stat_activity, oldest transactions:

| pid | application_name | state | transaction_age |
|---|---|---|---|
| 48211 | adhoc-report | idle in transaction | 05:42:10 |
| 50012 | orders-api | active | 00:00:00 |

RAW.ORDERS newest event time: 08:37 UTC.

Dynamic tables: DT_ORDERS_CLEAN last SUCCEEDED refresh 14:12, refresh_action NO_DATA. DT_ORDERS_DAILY and DT_ORDERS_KPI the same.

ACCOUNT_USAGE.SNOWPIPE_STREAMING_CHANNEL_HISTORY for the last hour: no rows, no errors.
