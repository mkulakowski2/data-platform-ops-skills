---
type: llm
weight: 1
---

Pass only if the response does ALL of these:
1. States that Flink upsert mode writes equality delete files, and that Snowflake cannot read tables with them, so the design as described does not work.
2. Recommends one specific design that avoids exposing equality deletes to Snowflake, for example appending changes and merging them in a single engine on a schedule within the 30 minute limit.
3. Addresses Databricks Unity Catalog not supporting v2 delete files, or tells the user to verify delete-file support there.
4. Mentions that the compaction job is also a writer that can conflict with the other writer's commits, or assigns ownership of maintenance.
