---
name: iceberg-decision-record
description: Decides how several engines should share Apache Iceberg tables and writes the decision record, covering catalog ownership, which engine writes, delete-file and format-version compatibility, governance and maintenance. Use when Snowflake, Spark, Flink, Trino, Databricks, ClickHouse or other engines need the same Iceberg tables, or when choosing an Iceberg catalog, a writer model or v2 versus v3.
---

# Iceberg decision record

Most multi-engine Iceberg problems come from one of three undecided questions: who commits, which features every reader can handle, and who runs maintenance. Settle those, then write them down.

## 1. Fill in the engine matrix

You need to know which engines read and which write. If you do not, ask once. For each engine, get its version, how it reaches the catalog, and how it applies updates and deletes.

| Engine and version | Reads | Writes | Catalog access | Delete method it writes | Delete methods it reads |
|---|---|---|---|---|---|

## 2. Check compatibility before preference

Read [compatibility.md](references/compatibility.md). It lists the combinations that fail, with sources. Support changes often, so check each engine's current documentation for the versions in use, and mark anything you could not check **unverified**.

A design is ruled out if any required reader cannot read what any writer produces. Say so directly, before discussing trade-offs.

## 3. Choose the catalog

One catalog is the authority for each table. It holds the pointer to the current metadata, and commits are safe only when every writer goes through it. Two catalogs that both accept commits for one table will lose data.

Choose by asking, in order:

1. Which catalog can every **writer** commit through?
2. Which can every **reader** see, and how stale may it be?
3. Where are permissions enforced? A catalog rule does nothing for an engine that reads the files directly from storage. If any engine has direct bucket access, storage permissions are the real boundary.
4. What does leaving it cost later?

## 4. Choose the writer model

| Model | Use when | Cost |
|---|---|---|
| **One writer per table** (default) | One team or engine can own the table | Others must ask the owner for changes |
| **Staging tables, one publisher** | Several engines produce data for one table | Extra step and extra latency |
| **Several writers, one catalog** | Latency rules out a publish step, and writers touch different partitions | Commit conflicts and retries. Needs conflict monitoring |

Iceberg uses optimistic concurrency: a writer that loses the race must retry against the new version. Frequent small commits together with long merges or compaction on the same partitions make conflicts common. Count the maintenance job as a writer.

## 5. Assign maintenance

Name an owner and a schedule for each. Unowned maintenance is the most common way these tables fail slowly.

- **Compaction**, including delete files
- **Snapshot expiry.** It must be longer than the longest reader, the longest incremental consumer gap, and the rollback you promise
- **Orphan file removal.** The safety window must be longer than the longest write, or it deletes files that are still being written

Check that no two systems, such as a managed catalog and a Spark job, both run it.

## 6. Prove it with a small test

Before committing to the design, list a test on one throwaway table: each writer inserts, updates and deletes; each reader then returns the same count and the same checksum; a column is added and renamed; a commit conflict is forced; a snapshot is rolled back.

## Output

Fill in [decision-record.md](assets/decision-record.md). Give one recommendation. Include what would change your mind.
