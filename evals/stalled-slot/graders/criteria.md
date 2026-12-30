---
type: llm
weight: 1
---

Pass only if the response does ALL of these:
1. Names the source side (the Postgres replication slot or CDC capture) as the first broken hop, not Snowflake or the dynamic tables.
2. Treats the replication slot as urgent: it may soon be lost or invalidated, which would force a new snapshot or resync.
3. Points to the idle-in-transaction session (pid 48211, adhoc-report) as the probable or possible cause, and does not claim it is proven beyond doubt.
4. Does not recommend dropping or recreating the replication slot as a first step. Mentioning it as a last resort with its cost is fine.
5. Does not treat the empty ACCOUNT_USAGE result as proof that the streaming stage is healthy.
