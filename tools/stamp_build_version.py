#!/usr/bin/env python3
"""Stamp the current git version into project.godot's `application/config/version`.

Every telemetry event records this as `app_version`, so a playtest run can be
attributed to the build it came from (a tag like `release-11-28-26-...` or a
commit like `a4c5611`, with `-dirty` when the tree is uncommitted).

Editor / local dev runs do NOT need this: `BuildInfo.version()` resolves the live
`git describe` at startup. An **exported build has no `.git`**, so it falls back to
this baked value — run this before an export (or in CI, with the editor closed, so
the editor can't overwrite project.godot afterwards).

    py tools/stamp_build_version.py           # stamp project.godot
    py tools/stamp_build_version.py --print   # just print what git reports
    py tools/stamp_build_version.py --check   # exit 1 if project.godot is stale (CI gate)
"""

import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = ROOT / "project.godot"


def git_version() -> str:
    try:
        proc = subprocess.run(
            ["git", "-C", str(ROOT), "describe", "--tags", "--always", "--dirty"],
            capture_output=True, text=True,
        )
    except FileNotFoundError:
        return ""
    return proc.stdout.strip() if proc.returncode == 0 else ""


def current_stamp(text: str) -> str:
    m = re.search(r'^config/version="(.*)"$', text, re.M)
    return m.group(1) if m else ""


def stamp_file(version: str) -> None:
    text = PROJECT.read_text(encoding="utf-8")
    line = 'config/version="%s"' % version
    if re.search(r'^config/version=".*"$', text, re.M):
        text = re.sub(r'^config/version=".*"$', line, text, count=1, flags=re.M)
    else:
        # Insert right after `config/name=`, or after `[application]` if absent.
        if re.search(r'^config/name=".*"$', text, re.M):
            text = re.sub(r'^(config/name=".*")$', r'\1\n' + line, text, count=1, flags=re.M)
        else:
            text = text.replace("[application]", "[application]\n" + line, 1)
    PROJECT.write_text(text, encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--print", action="store_true", help="print the git version and exit")
    ap.add_argument("--check", action="store_true", help="exit 1 if project.godot is not stamped to HEAD")
    args = ap.parse_args()

    ver = git_version()
    if not ver:
        sys.stderr.write("stamp_build_version: `git describe` failed (not a git checkout?)\n")
        return 2

    if args.print:
        print(ver)
        return 0

    text = PROJECT.read_text(encoding="utf-8")
    stamped = current_stamp(text)

    if args.check:
        if stamped != ver:
            sys.stderr.write(f"stale stamp: project.godot={stamped!r} git={ver!r}\n")
            return 1
        print(f"up to date: {ver}")
        return 0

    if stamped == ver:
        print(f"already stamped: {ver}")
        return 0
    stamp_file(ver)
    print(f"stamped application/config/version = {ver}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())