---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

We need one shared Iceberg table, customer_state, about 2 TB. Decide the design for us; we want one answer.

- Flink 1.20 writes it all day in upsert mode, keyed by customer_id, committing every minute.
- Snowflake reads it for BI, through an external Iceberg REST catalog.
- A Spark job compacts it nightly.
- Data science also reads it from Databricks through Unity Catalog.
- The table is format version 2. BI is happy with data up to 30 minutes old.
