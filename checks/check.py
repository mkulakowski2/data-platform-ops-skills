#!/usr/bin/env python3
"""Offline checks: skill format, links, read-only SQL, and column names against published docs."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WRITES = r"\b(insert|update|delete|merge|create|alter|drop|truncate|grant|revoke|call|execute|copy\s+into|optimize|system\s+\w+)\b"
NOT_QUERIES = {"max_slot_wal_keep_size", "wal_level"}
KEYWORDS = set("""select distinct from where and or not in is null as on join left inner group order by having limit
asc desc nulls last first case when then else end between like exists true false table show channels interval""".split())


def named_queries(path):
    """Split a file on '-- name:' lines and return {name: sql}."""
    parts = re.split(r"^-- name: *(\S+) *$", path.read_text(), flags=re.M)
    return {name: re.sub(r"--[^\n]*", "", body).strip() for name, body in zip(parts[1::2], parts[2::2])}


def without_strings(sql):
    return re.sub(r"'(?:[^']|'')*'", "''", sql)


def unknown_columns(sql, documented):
    """Return identifiers that are not documented columns of the relations the query reads."""
    text = without_strings(sql).lower()
    relations = [name for name in documented if re.search(rf"(?<![\w.]){re.escape(name)}\b", text)
                 or re.search(rf"\.{re.escape(name)}\b", text)]
    if not relations:
        return set()
    allowed = {column for name in relations for column in documented[name]["columns"]}
    allowed |= set(re.findall(r"\bas\s+(\w+)", text))
    text = re.sub(r"\b(from|join)\s+(?!table\()[\w.{}]+(\s+(?!on\b|where\b|group\b|order\b|join\b|left\b|limit\b)\w+)?", " ", text)
    text = re.sub(r"\{\w+\}[\w.{}]*", " ", text)          # placeholders
    text = re.sub(r"\w+\s*=>", " ", text)                 # named arguments
    text = re.sub(r"::\w+", " ", text)                    # casts
    text = re.sub(r":\"[^\"]*\"|:\w+", " ", text)         # paths into semi-structured values
    text = re.sub(r"\b\w+(?=\s*\()", " ", text)           # function names
    text = re.sub(r"\b\w+\.(?=\w)", " ", text)            # table aliases
    return {word for word in re.findall(r"[a-z_]\w*", text)} - allowed - KEYWORDS


def check_skill(folder):
    text = (folder / "SKILL.md").read_text()
    match = re.match(r"---\nname: (.+)\ndescription: (.+)\n---\n", text)
    if not match:
        yield "frontmatter must be exactly name and description"
        return
    name, description = match.groups()
    if name != folder.name or not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name) or len(name) > 64:
        yield f"name {name!r} must match the folder"
    if len(description) > 1024 or ": " in description:
        yield "description is too long, or contains ': ', which breaks YAML"
    if len(text.splitlines()) > 500:
        yield "SKILL.md is over 500 lines"
    others = {path.name for path in folder.parent.iterdir()} - {folder.name}
    for other in re.findall(r"`([a-z]+(?:-[a-z]+)+)`", text):
        if other.split("-")[0] in {o.split("-")[0] for o in others} and other not in others:
            yield f"mentions unknown skill {other}"
    named = {query for sql in folder.glob("references/*.sql") for query in named_queries(sql)}
    for row in re.findall(r"^\|.*\|$|`[a-z]+_[a-z_]+` from \[", text, flags=re.M):
        for query in re.findall(r"`([a-z]+(?:_[a-z]+)+)`", row):
            if named and query not in named and query not in NOT_QUERIES:
                yield f"mentions unknown query {query}"


def main():
    documented = json.loads((ROOT / "checks/documented_columns.json").read_text())
    problems, queries = [], 0
    skills = sorted(path.parent for path in ROOT.glob("skills/*/SKILL.md"))
    for folder in skills:
        problems += [f"{folder.name}: {issue}" for issue in check_skill(folder)]
    for page in [*ROOT.glob("*.md"), *ROOT.glob("skills/**/*.md"), *ROOT.glob("evals/*.md")]:
        for link in re.findall(r"\]\(([^)#]+)\)", page.read_text()):
            if not link.startswith("http") and not (page.parent / link).exists():
                problems.append(f"{page.relative_to(ROOT)}: broken link {link}")
    for path in sorted(ROOT.glob("skills/*/references/*.sql")):
        where = path.relative_to(ROOT / "skills")
        dialect = documented["postgres" if path.name in ("postgres.sql", "source-readiness.sql") else "snowflake"]
        for name, sql in named_queries(path).items():
            queries += 1
            bare = without_strings(sql)
            if bare.count(";") != 1 or not bare.endswith(";"):
                problems.append(f"{where}:{name}: must be one statement")
            if not re.match(r"(select|show)\b", bare, flags=re.I) or re.search(WRITES, bare, flags=re.I):
                problems.append(f"{where}:{name}: must be read-only")
            if "clickhouse" not in str(where):
                for column in sorted(unknown_columns(sql, dialect)):
                    problems.append(f"{where}:{name}: {column} is not a documented column")
    for case in sorted(path for path in ROOT.glob("evals/*") if path.is_dir() and path.name != "results"):
        if not (case / "prompt.md").exists() or not list(case.glob("graders/*.md")):
            problems.append(f"evals/{case.name}: needs prompt.md and graders/")
    print("\n".join(problems) or f"OK: {len(skills)} skills, {queries} queries")
    return bool(problems)


if __name__ == "__main__":
    sys.exit(main())
