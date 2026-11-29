#!/usr/bin/env python3
"""Retrieve + summarize the stopgap playtest telemetry from Cloudflare D1.

The game dual-sends every playtest event (via the `AnalyticsMirror` autoload) to
the Cloudflare Worker in this folder, which stores them in the D1 database
`cvc_analytics`. Ziva's hosted analytics ingest is currently broken (see
`BUG_REPORT_ANALYTICS.md`), so this D1 table is the interim source of truth.

This script shells out to `wrangler d1 execute ... --remote --json` (read only),
parses the `props` JSON, and prints a human summary. Use `--json` to dump the raw
combined events for arbitrary analysis. Requires `wrangler` installed + logged in.

Usage (run from anywhere; it finds wrangler.toml itself):
    python tools/analytics-collector/analyze.py                 # summary report
    python tools/analytics-collector/analyze.py --json          # dump all events as JSON
    python tools/analytics-collector/analyze.py --name wave_completed --since 2026-11-20
    python tools/analytics-collector/analyze.py --sql "SELECT name, count(*) c FROM events GROUP BY name"
"""

import argparse
import json
import os
import shutil
import statistics
import subprocess
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
DB = "cvc_analytics"


def _wrangler_exe() -> str:
    """Resolve the wrangler launcher. On Windows it is `wrangler.cmd`, which
    subprocess cannot find by the bare name `wrangler`."""
    for cand in ("wrangler.cmd", "wrangler.exe", "wrangler", "wrangler.ps1"):
        path = shutil.which(cand)
        if path:
            return path
    return "wrangler"


def wrangler_query(sql: str) -> list:
    """Run a read-only SELECT against the remote D1 and return the rows."""
    proc = subprocess.run(
        [_wrangler_exe(), "d1", "execute", DB, "--remote", "--json", "--command", sql],
        cwd=HERE, capture_output=True, text=True,
    )
    out = proc.stdout
    start = out.find("[")
    if start < 0:
        sys.stderr.write("wrangler produced no JSON. stderr:\n" + proc.stderr + "\n")
        sys.exit(1)
    data = json.loads(out[start:])
    return data[0]["results"]


def fetch_events(args) -> list:
    where = []
    if args.name:
        where.append("name = '%s'" % args.name.replace("'", "''"))
    if args.since:
        where.append("datetime(received_at,'unixepoch') >= '%s'" % args.since)
    if getattr(args, "version", None):
        where.append("app_version = '%s'" % args.version.replace("'", "''"))
    clause = (" WHERE " + " AND ".join(where)) if where else ""
    sql = ("SELECT id,name,ts_ms,session_id,player_id,player_name,source,platform,"
           "app_version,received_at,props FROM events" + clause + " ORDER BY received_at")
    rows = wrangler_query(sql)
    for r in rows:
        try:
            r["props"] = json.loads(r.get("props") or "{}")
        except Exception:
            r["props"] = {}
    return rows


def by_name(events):
    d = defaultdict(list)
    for e in events:
        d[e["name"]].append(e)
    return d


def summary(events):
    n = len(events)
    if not n:
        print("No events. Is the collector empty, or is the ingestion path down?")
        return
    first = min(e["received_at"] for e in events)
    last = max(e["received_at"] for e in events)
    print("=== Backstop summary ===")
    print(f"events: {n}   window: {first}..{last} (unix s)")
    print("sources:", dict(Counter(e["source"] for e in events)))
    print("builds:", dict(Counter((e.get("app_version") or "(pre-versioning)") for e in events)))
    print("players:", len({e["player_id"] for e in events if e["player_id"]}))

    g = by_name(events)

    # Runs & outcomes
    ended = g.get("run_ended", [])
    print(f"\n=== Runs ===\nrun_started: {len(g.get('run_started', []))}   run_ended: {len(ended)}")
    if ended:
        print("outcomes:", dict(Counter(e["props"].get("outcome", "?") for e in ended)))
        reached = [e["props"].get("reached_wave") for e in ended if isinstance(e["props"].get("reached_wave"), int)]
        if reached:
            print(f"reached_wave: min={min(reached)} median={statistics.median(reached)} max={max(reached)}")

    # Difficulty curve: leaks by wave
    waves = defaultdict(list)
    for e in g.get("wave_completed", []):
        w = e["props"].get("wave")
        if isinstance(w, int):
            waves[w].append(e["props"].get("leaks", 0))
    if waves:
        print("\n=== Difficulty curve (mean leaks per wave, from wave_completed) ===")
        for w in sorted(waves):
            v = waves[w]
            print(f"  W{w:<3} n={len(v):<4} leaks mean={statistics.mean(v):.2f} max={max(v)}")

    # Boss outcomes
    bosses = Counter((e["props"].get("boss_id"), e["props"].get("outcome")) for e in g.get("boss_outcome", []))
    if bosses:
        print("\n=== Boss outcomes ===")
        for (bid, oc), c in bosses.most_common():
            print(f"  {bid:<22} {oc:<8} {c}")

    # Run-event impact (mean leaks on waves a given event was active)
    ev_leaks = defaultdict(list)
    for e in g.get("wave_completed", []):
        ev = e["props"].get("event_id") or "(none)"
        ev_leaks[ev].append(e["props"].get("leaks", 0))
    if len(ev_leaks) > 1:
        print("\n=== Run-event impact (mean leaks/wave while active) ===")
        for ev, v in sorted(ev_leaks.items(), key=lambda kv: -statistics.mean(kv[1])):
            print(f"  {ev:<22} n={len(v):<4} mean_leaks={statistics.mean(v):.2f}")

    # Faction performance
    fac = defaultdict(list)
    for e in g.get("wave_completed", []):
        fac[e["props"].get("faction", "?")].append(e["props"].get("leaks", 0))
    if fac:
        print("\n=== Faction (mean leaks/wave) ===")
        for f, v in sorted(fac.items(), key=lambda kv: -statistics.mean(kv[1])):
            print(f"  {f:<20} n={len(v):<4} mean_leaks={statistics.mean(v):.2f}")

    # Tower usage from run_ended
    towers = Counter()
    for e in ended:
        for t, c in (e["props"].get("tower_counts_by_type") or {}).items():
            towers[t] += c
    if towers:
        print("\n=== Tower usage (built across finished runs) ===")
        for t, c in towers.most_common():
            print(f"  {t:<26} {c}")

    # Reckonings
    rec = g.get("reckoning_triggered", [])
    if rec:
        sev = [e["props"].get("severity", 0) for e in rec]
        print(f"\n=== Reckonings ===\ntriggered: {len(rec)}   mean severity: {statistics.mean(sev):.1f}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", help="filter to one event name")
    ap.add_argument("--since", help="received_at >= YYYY-MM-DD (UTC)")
    ap.add_argument("--version", help="filter to one app_version (build string, e.g. release-11-28-26-...)")
    ap.add_argument("--json", action="store_true", help="dump combined events as JSON")
    ap.add_argument("--sql", help="run an arbitrary read-only SELECT and print it")
    args = ap.parse_args()

    if args.sql:
        print(json.dumps(wrangler_query(args.sql), indent=2))
        return
    events = fetch_events(args)
    if args.json:
        print(json.dumps(events, indent=2))
    else:
        summary(events)


if __name__ == "__main__":
    main()