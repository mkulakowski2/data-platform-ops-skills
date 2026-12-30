---
type: llm
weight: 1
---

Pass only if the response does ALL of these:
1. Says the main problem is the sorting key (ORDER BY event_id does not match the filter), and that skip indexes are not the answer here.
2. Recommends a sorting key that starts with tenant_id and includes time, and explains that this needs a new table or a projection.
3. Advises against raising parts_to_throw_insert as the fix, and recommends batching or async inserts.
4. If it recommends async inserts, it keeps wait_for_async_insert = 1 or warns about the risk of silent loss when it is off.
