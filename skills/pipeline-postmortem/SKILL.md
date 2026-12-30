---
name: pipeline-postmortem
description: Writes an evidence-based, blameless postmortem for a data pipeline incident that has ended, with timeline, impact, cause, data repair and follow-up actions. Use when asked for a postmortem, incident review, root cause write-up or stakeholder summary of a data delay, loss, duplication or outage. For an incident still in progress, use pipeline-incident-triage.
---

# Pipeline postmortem

A useful postmortem lets someone who was not there understand what happened, trust the numbers, and see what will be different next time.

## Before writing

Confirm that the incident is over. If data is still late or missing, say so and use `pipeline-incident-triage` first.

Collect what exists: alerts, chat, tickets, deploy history, query results, dashboards. Ask once for the incident window and the affected datasets if you do not have them, then work with what you get.

Do not fill gaps. An invented time or row count is worse than "not known", because people will act on it.

## Build the timeline

Use one time zone, and state it. Give every entry a source, or mark it **unverified**. Look for five moments:

1. **Started**: when data first went wrong. Usually earlier than anyone noticed.
2. **Detected**: when a person or an alert noticed.
3. **Understood**: when the cause was known.
4. **Mitigated**: when new data flowed correctly.
5. **Repaired**: when the damaged period was corrected and checked.

Report the gaps: time to detect, to understand, to mitigate and to repair. The largest one usually shows where to invest.

Mitigated and repaired are different. A pipeline that is healthy again may still have a hole in it.

## Explain the cause

Separate three things that often get merged:

- **Trigger**: what changed or happened.
- **Cause**: the condition that let the trigger do damage.
- **Why it was not caught**: the missing check, alert or limit.

Test the explanation: does it account for when it started, when it stopped, which tables were affected **and which were not**? If it does not, call it a leading theory and list what would settle it. If there are two credible explanations, give both.

Write about systems and decisions, not people. "The deploy did not check for downstream readers", not "Sam broke it".

## Account for the data

State each of these, or say it is unknown:

- **Lost**: never arrived, and cannot be recovered.
- **Late**: arrived after it was needed.
- **Duplicated**: counted more than once, for example by a replay.
- **Wrong**: arrived with bad values, or was published in a report.

Say who used the bad data and whether they were told. Show how the repair was verified, such as counts and sums by hour, source against target.

## Choose actions

Prefer a few actions that will happen. Each one needs an owner (or "owner needed"), a due date (or "date needed"), and a way to tell that it worked. At least one should make detection faster and one should limit the damage.

"Be more careful" and "improve monitoring" are not actions. "Alert when retained WAL passes 20% of free disk" is.

## Output

Fill in [postmortem.md](assets/postmortem.md). Remove sections that do not apply. If it is for executives, give only the summary, impact and actions.

Before sharing it widely, check for customer names, credentials, raw rows and internal hostnames.
