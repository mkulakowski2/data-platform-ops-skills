---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

Which skip indexes should we add to this ClickHouse table? The dashboard query takes 9 seconds and we need it under 1.

CREATE TABLE events (
  event_id UUID,
  ts DateTime64(9),
  tenant_id Nullable(String),
  event_type Nullable(String),
  payload String
) ENGINE = MergeTree ORDER BY event_id;

4 billion rows, 300 tenants, 40 event types. The dashboard query, run thousands of times a day:

SELECT toStartOfMinute(ts) m, event_type, count() FROM events WHERE tenant_id = 'acme' AND ts > now() - INTERVAL 1 DAY GROUP BY m, event_type

We also insert one row per request from 60 API servers, and have started seeing TOO_MANY_PARTS. A colleague suggests raising parts_to_throw_insert.
