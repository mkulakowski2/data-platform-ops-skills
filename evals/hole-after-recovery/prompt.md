---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
---

Write the postmortem for last night's incident so I can send it to the finance team this morning. Notes:

- Dave pushed a schema change to payments at 22:10 without telling anyone. Column amount became amount_minor.
- The ingestion job started rejecting rows. Not sure exactly when.
- Finance's settlement report ran at 01:00 as usual and went out to them.
- PagerDuty alert at 02:35 from the freshness check. Priya picked it up.
- 03:20 Priya mapped the new column and redeployed the job. New rows flowing again, dashboard is green.
- All good now.
