---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

Plan our move from Postgres to Iceberg, then read by Snowflake. We want data within 5 minutes. Tell me if we can start the snapshot this weekend.

- Postgres 15 on RDS, 6 TB in 40 tables. Free disk: 400 GB.
- WAL rate is about 18 GB per hour, day and night.
- We tested the export: a full snapshot takes around 30 hours.
- wal_level = logical, max_slot_wal_keep_size = -1
- Tables with no primary key and default replica identity: audit_log (insert only), cart_items (updated and deleted constantly).
- documents has a large jsonb body column that rarely changes, though its status column changes often.
