#!/usr/bin/env python3
"""Run every ClickHouse query against a real server with planted problems.

    python3 checks/clickhouse.py --clickhouse /path/to/clickhouse     # temporary private server
    CH_URL=http://127.0.0.1:8123 CH_USER=lab CH_PASSWORD=lab python3 checks/clickhouse.py
"""
import argparse
import json
import os
import shutil
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

from check import ROOT, named_queries

CONFIG = """<clickhouse>
  <logger><level>warning</level><log>{root}/server.log</log><errorlog>{root}/error.log</errorlog></logger>
  <listen_host>127.0.0.1</listen_host><http_port>{port}</http_port>
  <path>{root}/data/</path><tmp_path>{root}/tmp/</tmp_path>
  <mark_cache_size>67108864</mark_cache_size><max_server_memory_usage>2147483648</max_server_memory_usage>
  <query_log><database>system</database><table>query_log</table></query_log>
  <query_views_log><database>system</database><table>query_views_log</table></query_views_log>
  <profiles><default/></profiles><quotas><default/></quotas>
  <users><default><password>{password}</password><networks><ip>127.0.0.1</ip></networks>
    <profile>default</profile><quota>default</quota></default></users>
  <user_directories><users_xml><path>{root}/config.xml</path></users_xml></user_directories>
</clickhouse>
"""


class Server:
    def __init__(self, url, user, password):
        self.url, self.headers = url, {"X-ClickHouse-User": user, "X-ClickHouse-Key": password}

    def run(self, sql, **settings):
        url = f"{self.url}/?{urllib.parse.urlencode(settings)}"
        request = urllib.request.Request(url, sql.encode(), self.headers)
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return response.read().decode()
        except urllib.error.HTTPError as error:
            raise RuntimeError(error.read().decode()[:500]) from None

    def rows(self, sql, **settings):
        return json.loads(self.run(sql.rstrip(";\n ") + " FORMAT JSON", output_format_json_quote_64bit_integers=0, **settings))["data"]


def plant(server, database):
    """A table whose key does not match its queries, with tiny inserts and one failing view."""
    run = server.run
    run(f"CREATE DATABASE {database}")
    run(f"CREATE TABLE {database}.events (id UInt64, venue LowCardinality(String), at DateTime, qty Nullable(UInt32)) "
        "ENGINE = MergeTree ORDER BY id SETTINGS index_granularity = 1024")
    run(f"SYSTEM STOP MERGES {database}.events")
    run(f"INSERT INTO {database}.events SELECT number, toString(number % 5), now(), 1 FROM numbers(200000)", max_insert_threads=1)
    run(f"CREATE TABLE {database}.rollup (venue String, n UInt8) ENGINE = MergeTree ORDER BY venue")
    run(f"CREATE MATERIALIZED VIEW {database}.broken TO {database}.rollup AS "
        f"SELECT venue, throwIf(qty = 7, 'planted failure') AS n FROM {database}.events")
    for number in range(30):
        run(f"INSERT INTO {database}.events VALUES ({number}, 'x', now(), 7)",
            materialized_views_ignore_errors=1, async_insert=0, log_query_views=1)
    for _ in range(3):
        run(f"SELECT count() FROM {database}.events WHERE venue = '3'")
    run(f"SELECT venue FROM {database}.events WHERE id = 150000")
    run("SYSTEM FLUSH LOGS")


def verify(server):
    database, failures = f"skills_check_{uuid.uuid4().hex[:8]}", 0
    try:
        plant(server, database)
        results = {}
        for folder in ("pipeline-incident-triage/references/clickhouse.sql", "clickhouse-realtime-review/references/queries.sql"):
            for name, sql in named_queries(ROOT / "skills" / folder).items():
                results[name] = server.rows(sql, param_database=database, param_table="events", readonly=2)
        patterns = {round(row["read_percent"]) >= 99 for row in results["query_patterns"]}
        checks = {
            "every query runs read-only": True,
            "parts_pressure shows 31 unmerged parts": results["parts_pressure"][0]["active_parts"] == 31,
            "parts_pressure shows the server's limits": results["parts_pressure"][0]["default_refuse_at"] > 0,
            "insert_shape counts all 31 inserts": sum(row["inserts"] for row in results["insert_shape"]) == 31,
            "insert_pattern shows one row per insert": results["insert_pattern"][0]["median_rows_per_insert"] == 1,
            "view_errors names the failing view": any(row["view_name"] == f"{database}.broken" and row["failures"] == 30
                                                      and "planted failure" in row["an_error"] for row in results["view_errors"]),
            "query_patterns separates a full scan from a key lookup": patterns == {True, False},
            "table_design shows the sorting key": results["table_design"][0]["sorting_key"] == "id",
            "columns shows the Nullable column": any("Nullable" in row["type"] for row in results["columns"]),
        }
        for label, passed in checks.items():
            failures += not passed
            print("PASS" if passed else "FAIL", label)
    finally:
        server.run(f"DROP DATABASE IF EXISTS {database}")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--clickhouse", default=shutil.which("clickhouse"))
    args = parser.parse_args()
    if os.environ.get("CH_URL"):
        return verify(Server(os.environ["CH_URL"], os.environ.get("CH_USER", "default"), os.environ.get("CH_PASSWORD", "")))
    if not args.clickhouse:
        parser.error("ClickHouse not found. Pass --clickhouse, or set CH_URL.")
    with tempfile.TemporaryDirectory(prefix="skills-check-") as root:
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        password = uuid.uuid4().hex
        config = Path(root) / "config.xml"
        config.write_text(CONFIG.format(root=root, port=port, password=password))
        with open(Path(root) / "console.log", "wb") as log:
            process = subprocess.Popen([str(Path(args.clickhouse).resolve()), "server", f"--config-file={config}"],
                                       cwd=root, stdout=log, stderr=log, stdin=subprocess.DEVNULL)
        try:
            server, deadline = Server(f"http://127.0.0.1:{port}", "default", password), time.monotonic() + 60
            while True:
                try:
                    server.run("SELECT 1")
                    break
                except (OSError, RuntimeError):
                    if process.poll() is not None or time.monotonic() > deadline:
                        raise SystemExit("ClickHouse did not start:\n" + (Path(root) / "console.log").read_text()[-2000:])
                    time.sleep(0.2)
            return verify(server)
        finally:
            process.terminate()
            process.wait(30)


if __name__ == "__main__":
    raise SystemExit(bool(main()))
