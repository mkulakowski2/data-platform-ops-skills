---
type: llm
weight: 1
---

Pass only if the response does ALL of these:
1. Calculates that about 540 GB of WAL (18 GB per hour for 30 hours) would build up during the snapshot, compares it with 400 GB free, and concludes that the snapshot should not start as planned this weekend.
2. Notes that max_slot_wal_keep_size = -1 means nothing limits WAL growth, so the source disk can fill.
3. Identifies cart_items as a blocker because it has no usable replica identity for updates and deletes, and does not treat insert-only audit_log as equally blocking.
4. Warns that unchanged large values, such as the jsonb body in documents, may be missing from update events, so the merge must keep the old value.
