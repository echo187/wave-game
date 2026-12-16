#!/usr/bin/env python3
"""Single sweep runner for the headless test suites (ROADMAP Tier 0 #5).

Runs every tests/_test_*.gd headless with a per-suite timeout and prints one
summary line. Skips tests/_test_driver.gd (a probe with no pass/fail checks).
A suite FAILS on: timeout, non-zero exit code, a "**FAIL**" marker, a non-zero
"FAILURES: n" summary, "SCRIPT ERROR" or "Parse Error".

Usage (on Windows use the `py` launcher; plain `python` may not be on PATH):
    py tools/sweep.py                 # full sweep
    py tools/sweep.py save            # only suite names containing "save"
    py tools/sweep.py --timeout 60    # per-suite timeout in seconds (default 180)
    py tools/sweep.py --list          # list suites and exit
Set GODOT to override the Godot console exe path.
"""
import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "C:/Tools/Godot_v4.7.2-stable_win64_console.exe")
SKIP = {"_test_driver.gd"}  # probe with no pass/fail checks
FAIL_MARKERS = [
    ("**FAIL**", re.compile(r"\*\*FAIL\*\*")),
    ("FAILURES", re.compile(r"FAILURES:\s*[1-9]")),
    ("SCRIPT ERROR", re.compile(r"SCRIPT ERROR")),
    ("Parse Error", re.compile(r"Parse Error")),
]


def find_suites(name_filter):
    out = []
    for p in sorted((ROOT / "tests").glob("_test_*.gd")):
        if p.name in SKIP:
            continue
        if name_filter and name_filter not in p.name:
            continue
        out.append(p)
    return out


def judge(out, code, timed_out):
    reasons = []
    if timed_out:
        reasons.append("TIMEOUT")
    if code != 0:
        reasons.append(f"exit {code}")
    for label, rx in FAIL_MARKERS:
        if rx.search(out):
            reasons.append(label)
    return reasons


def run_one(path, timeout):
    cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", f"tests/{path.name}"]
    t0 = time.time()
    timed_out = False
    try:
        proc = subprocess.run(
            cmd, cwd=str(ROOT), stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, errors="replace", timeout=timeout,
        )
        out, code = proc.stdout or "", proc.returncode
    except subprocess.TimeoutExpired as e:
        out = (e.stdout or "") if isinstance(e.stdout, str) else ""
        code = -1
        timed_out = True
    return out, code, timed_out, time.time() - t0


def main():
    ap = argparse.ArgumentParser(description="Headless test sweep with timeout + summary")
    ap.add_argument("filter", nargs="?", default="", help="only suites whose name contains this")
    ap.add_argument("--timeout", type=int, default=180, help="per-suite timeout seconds (default 180)")
    ap.add_argument("--list", action="store_true", help="list suites and exit")
    args = ap.parse_args()

    suites = find_suites(args.filter)
    if args.list:
        for p in suites:
            print(p.name)
        print(f"{len(suites)} suites")
        return 0
    if not suites:
        print("no suites matched")
        return 1

    failed = []
    t_all = time.time()
    for p in suites:
        out, code, timed_out, dt = run_one(p, args.timeout)
        reasons = judge(out, code, timed_out)
        if reasons:
            failed.append((p.name, reasons))
            print(f"FAIL  {p.name}  ({dt:.1f}s)  [{', '.join(reasons)}]")
            shown = 0
            for line in out.splitlines():
                if any(rx.search(line) for _, rx in FAIL_MARKERS) or "ERROR" in line:
                    print("      " + line.strip()[:200])
                    shown += 1
                    if shown >= 12:
                        print("      ...")
                        break
        else:
            print(f"ok    {p.name}  ({dt:.1f}s)")
    total = time.time() - t_all
    passed = len(suites) - len(failed)
    print(f"\nSWEEP: {passed}/{len(suites)} passed, {len(failed)} failed, {total:.1f}s")
    if failed:
        print("FAILED: " + ", ".join(name for name, _ in failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
