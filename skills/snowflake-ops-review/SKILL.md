---
name: snowflake-ops-review
description: Reviews a Snowflake account's cost and pipeline health from ACCOUNT_USAGE and returns a short, ranked list of fixes with evidence. Covers idle and overloaded warehouses, expensive query patterns, failing tasks, dynamic table failures and full refreshes, serverless spend and Iceberg compaction. Use for a Snowflake health check, cost review, quick wins or warehouse sizing. For a live incident, use pipeline-incident-triage.
---

# Snowflake operations review

Return a few changes worth making, not a list of everything measured.

## Ground rules

- Read-only. Recommend changes; do not make them.
- State the window. `ACCOUNT_USAGE` lags by 45 minutes to 8 hours depending on the view, so end the window at the start of today.
- Query text can contain personal data. Group by hash, and fetch the text of a query only when it is needed.
- The role needs access to `SNOWFLAKE.ACCOUNT_USAGE`. If a view is not available, say which part of the review is missing.
- Running the review costs credits. Use a small warehouse and a 14-day window unless asked for more.

## 1. Collect

Run the queries in [queries.sql](references/queries.sql). Start with `spend_by_service`, because warehouses may not be where the money goes.

| Question | Query |
|---|---|
| Where does the money go? | `spend_by_service`, `warehouse_cost` |
| Is a warehouse the wrong size? | `warehouse_load`, `memory_spill` |
| Which queries cost the most? | `expensive_patterns` |
| What fails? | `task_failures`, `dynamic_table_health` |
| What does Iceberg upkeep cost? | `iceberg_compaction` |

## 2. Interpret

**Warehouses.** Use cost, load and spill together; one alone misleads.

| Idle share | Queueing | Remote spill | Likely fix |
|---|---|---|---|
| High | Low | Low | Shorter auto-suspend, or combine warehouses |
| Low | High | Low | More clusters, or move a workload. A larger size is not the first choice |
| Any | Any | High | Fix the query first, then try a larger size |
| Low | Low | Low | Leave it alone. Try one size smaller only with a before-and-after test |

- Idle credits are metered compute minus compute attributed to queries. Queries of about 100 ms or less are not attributed, so a warehouse serving many tiny queries looks idler than it is.
- Adaptive Warehouses have no attributed value. Do not report them as idle.
- Suspending drops the local cache. A very short auto-suspend can make a dashboard warehouse slower and no cheaper. Each resume bills at least 60 seconds.

**Query patterns.** Rank by total credits, not by the slowest run. A two-second query run 200,000 times often matters more than one 20-minute query.

**Dynamic tables.** Fix `FAILED` first; `UPSTREAM_FAILED` clears by itself. A high share of `FULL` or `REINITIALIZE` refreshes means each refresh redoes the work. Check the refresh mode reason before suggesting a rewrite, since a full refresh is sometimes the cheaper choice.

**Tasks.** Group by error. One cause often explains many failures. A task that has failed every time for weeks may no longer be needed: ask before fixing it.

## 3. Rank

For each finding, give the saving or benefit **per month**, the effort and the risk. Compute savings from the measured numbers and show the arithmetic. If you cannot estimate it, say so. Do not convert credits to money unless the user gives a price.

Do not add up savings that overlap, such as removing a query and shrinking the warehouse it runs on.

## Output

```
WINDOW: <dates> · CREDITS: <total> · NOT COVERED: <views or areas>

TOP FIXES (five at most)
1. <Change> on <object>
   Evidence: <numbers, query name>
   Benefit: <credits per month, with arithmetic, or "not estimated">
   Risk and how to undo it:
   How to check it worked:

HEALTHY: <what looked fine, in a line>
WATCH: <not worth acting on yet, and the level that would change that>
```

If nothing is worth changing, say that.
