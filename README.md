# Data Platform Ops Skills

Skills that help an AI coding agent run data platforms built on Postgres, Apache Iceberg, Snowflake and ClickHouse. They focus on the decisions that go wrong between systems, where no single vendor's documentation covers the whole path.

| Skill | Use it when |
|---|---|
| [pipeline-incident-triage](skills/pipeline-incident-triage/SKILL.md) | Data is late, missing or stuck, and you need the first broken hop |
| [pipeline-postmortem](skills/pipeline-postmortem/SKILL.md) | The incident is over, and you need an honest write-up |
| [iceberg-decision-record](skills/iceberg-decision-record/SKILL.md) | Several engines must share Iceberg tables |
| [postgres-to-iceberg-plan](skills/postgres-to-iceberg-plan/SKILL.md) | You are moving Postgres tables into a lakehouse |
| [snowflake-ops-review](skills/snowflake-ops-review/SKILL.md) | You want a ranked list of cost and reliability fixes |
| [clickhouse-realtime-review](skills/clickhouse-realtime-review/SKILL.md) | A ClickHouse table is slow, or is about to go to production |

They follow the open [Agent Skills](https://agentskills.io/specification) format.

## Install

In Claude Code:

```
/plugin marketplace add mkulakowski2/data-platform-ops-skills
/plugin install data-platform-ops@data-platform-ops-skills
```

For other tools that support Agent Skills, copy the folders you want from `skills/` into the tool's skills folder.

Then describe the problem in your own words, for example: "Our orders table in Snowflake stopped updating at 08:40. It comes from Postgres through Openflow. What broke?"

## How they work

- **Evidence first.** Claims are labelled confirmed, likely or unknown. Missing evidence is reported, not guessed.
- **Read-only.** Every bundled query reads and never writes. The skills tell the agent to leave changes to you.
- **You do not need to connect anything.** Paste query results, or let the agent run the queries if it has access.

The skills are instructions, not a security boundary. If you give an agent database access, use a read-only account. Query results become part of the conversation with your AI provider, so check your data policy first.

## What has been tested

| Check | Result |
|---|---|
| Snowflake and Postgres column names match the public documentation | Checked by `checks/check.py`, against docs from 30 December 2026 |
| ClickHouse queries find planted problems on a real server | Checked by `checks/clickhouse.py`, on ClickHouse 26.8 |
| Answers to six realistic cases | Passed 6 of 6 with the skills, 3 of 6 without. See [evals](evals/README.md) for the limits of this |
| Snowflake queries on a real account | **Not tested** |
| Postgres queries run on a real server | All run without errors on Postgres 13 and 18, in the CI workflow. The database is nearly empty, so this does not show that they find problems |

```bash
python3 checks/check.py
python3 checks/clickhouse.py --clickhouse /path/to/clickhouse
```

Both need only Python 3.9 or later.

Vendor features change often, especially [Iceberg engine support](skills/iceberg-decision-record/references/compatibility.md). Check anything a decision depends on.

## Related projects

These cover single products in more depth: [ClickHouse/agent-skills](https://github.com/ClickHouse/agent-skills) and [Snowflake-Labs/coco-skills](https://github.com/Snowflake-Labs/coco-skills).

## License

[MIT](LICENSE). This is a personal project, not an official product of any company named here.
