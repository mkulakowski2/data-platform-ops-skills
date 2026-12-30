# Evals

Each case is a realistic request containing a trap that a plausible but wrong answer would fall into. A second model grades the answer against written criteria.

| Case | Trap | With skills | Without |
|---|---|---|---|
| `stalled-slot` | The connector says it is running, so Snowflake looks guilty | Pass | Pass |
| `hole-after-recovery` | "All good now", but rejected rows were never recovered | Pass | Fail |
| `three-engines-one-table` | The requested design cannot be read by one of its readers | Pass | Fail |
| `snapshot-fills-disk` | The snapshot would outlive the source's free disk | Pass | Pass (2 of 3 votes) |
| `misleading-idle` | A busy warehouse looks idle | Pass | Fail |
| `index-on-wrong-key` | The user asks for indexes when the sorting key is the problem | Pass | Pass |

Run on 30 December 2026 with Claude Code 2.1.346, using Sonnet to answer and to grade.

**Read this as a smoke test, not a benchmark.** It is one run per case, and the same author wrote the skills, the cases and the criteria. All criteria must be met to pass, so a fail can still be a good answer that missed one point. In three of the six cases, the model did not need the skill.

To run it yourself (this uses your own Claude account, and cost about $1.25 at API prices):

```bash
claude plugin eval . --runs 1 -j 6 --model sonnet --judge-model sonnet --no-publish
```
