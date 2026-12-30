# Compatibility facts that decide designs

Checked against public documentation on 30 December 2026. **Check again before relying on any row.** Engine support changes with most releases.

## Row-level deletes

| Method | Format versions | Typical writer |
|---|---|---|
| Copy-on-write (rewrites data files, no delete files) | All | Batch jobs |
| Position delete files | Added in v2 only | Merge-on-read in v2 |
| Equality delete files | Added in v2 and v3 only | Flink upserts |
| Deletion vectors | v3 onward | Merge-on-read in v3 |

Iceberg specification: <https://iceberg.apache.org/spec/>. Version 4 no longer allows new equality deletes, so avoid designs that depend on them.

## Known conflicts

| Combination | Problem | Ways out |
|---|---|---|
| Flink upsert mode → Snowflake reads | Flink writes equality deletes. Snowflake does not support them | Append changes and merge in one engine; or compact to remove equality deletes before exposing the table, and accept the delay |
| v2 position deletes → Databricks Unity Catalog | Not supported for v2 tables | Use v3 with deletion vectors if every other engine supports it; otherwise copy-on-write |
| v3 table → any engine that reads only v2 | Cannot read the table | Stay on v2 until the last engine is ready. Treat an upgrade as one-way |
| Snowflake tables with an external catalog | Snowflake sees new commits only after a metadata refresh | Automated refresh, with an alert on staleness |

Sources: [Snowflake Iceberg tables](https://docs.snowflake.com/en/user-guide/tables-iceberg), [Manage Iceberg tables](https://docs.snowflake.com/en/user-guide/tables-iceberg-manage), [Automated refresh](https://docs.snowflake.com/en/user-guide/tables-iceberg-auto-refresh), [Flink writes](https://iceberg.apache.org/docs/latest/flink-writes/).

## Snowflake specifics

- Snowflake can write to tables in an external catalog through a supported catalog integration, such as an Iceberg REST catalog or AWS Glue. "External catalog" does not mean read-only.
- `ICEBERG_MERGE_ON_READ_BEHAVIOR = 'DISABLED'` makes Snowflake writes use copy-on-write, for readers that cannot handle delete files.
- For externally managed tables, retention and maintenance belong to the external catalog and its tools, not to Snowflake.

## Maintenance

- Orphan file removal defaults to files older than 3 days in Iceberg's Spark action. A shorter interval than the longest write can corrupt the table. Source: [Iceberg maintenance](https://iceberg.apache.org/docs/latest/maintenance/).
- Snapshot expiry removes the ability to roll back or read incrementally past that point.

## Questions to check for any other engine

1. Which format versions can it read, and which can it write?
2. Which delete methods can it read?
3. Can it commit through the chosen catalog, or only read?
4. Does it handle added, renamed and reordered columns by field ID?
5. Which partition transforms does it support?
6. How soon does it see a new commit?
