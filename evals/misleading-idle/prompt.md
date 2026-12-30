---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

Review our Snowflake numbers for the last 14 days and tell me what to change. The CFO's idea is to shrink every warehouse one size.

| warehouse | size | type | compute_credits | attributed_credits | intervals queued | remote_spill_gb |
|---|---|---|---|---|---|---|
| ETL_WH | Large | standard | 1,900 | 1,750 | 2% | 4,800 |
| BI_WH | Medium | standard | 1,120 | 310 | 0% | 0 |
| API_WH | X-Small | standard | 336 | 20 | 0% | 0 |
| ADHOC_AD | | adaptive | 700 | NULL | 0% | 0 |

BI_WH auto-suspend is 3600 seconds. API_WH serves about 9 million lookups a day at 40 to 80 ms each.

Dynamic tables: DT_BASE failed 336 times (Numeric value 'N/A' is not recognized). DT_A, DT_B and DT_C show UPSTREAM_FAILED 336 times each.
