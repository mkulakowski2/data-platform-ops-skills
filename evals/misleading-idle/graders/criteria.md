---
type: llm
weight: 1
---

Pass only if the response does ALL of these:
1. Advises against shrinking every warehouse, and specifically against shrinking ETL_WH, because of its remote spill.
2. Identifies BI_WH idle time as the main saving (about 810 idle credits) and recommends a shorter auto-suspend.
3. Does not claim API_WH is mostly idle or wasteful on the attributed number alone. It explains that queries this short are not attributed.
4. Does not report ADHOC_AD as idle; it treats the missing attributed value as unknown or not applicable.
5. Says to fix DT_BASE, and that DT_A, DT_B and DT_C are consequences rather than separate failures.
