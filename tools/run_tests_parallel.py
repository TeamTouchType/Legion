#!/usr/bin/env python3
"""Run Legion's whole gdUnit4 suite split across several headless Godot processes at once.

Owner, 9 Dec 2026: "these tests are getting a bit out of hand, slowing us down a lot". The single-process run
takes about 12 minutes; split four ways it takes about a quarter of that.

Each shard is fully isolated:
  * its own HOME, so Godot's user:// (decks, series saves, campaign run, gems, audio test settings) is a fresh
    folder per shard and no two shards ever touch the same file (nor the owner's real saves);
  * its own gdUnit report folder.
Test files are dealt to shards longest first, by each file's run time on the last run (TIMINGS, written after
every run; a file never timed counts by its size), so the shards finish close together. Shard logs and a
combined summary go to --out (default: a temp folder).

Usage, from the repo root:
  python3 -I tools/run_tests_parallel.py                 # 4 shards, every test under legion/tests
  python3 -I tools/run_tests_parallel.py --shards 6
  python3 -I tools/run_tests_parallel.py tests/unit/rules tests/unit/ui     # only these folders / files
Exit status 1 when any test failed or a shard did not finish. Observations only: it reports what gdUnit says.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "legion")
GODOT = "/Applications/Godot.app/Contents/MacOS/Godot"
ANSI = re.compile(r"\x1b\[[0-9;]*m")
SUMMARY = re.compile(r"Overall Summary: (\d+) test cases \| (\d+) errors \| (\d+) failures")
TIMINGS = os.path.join(ROOT, "tools", "test_timings.json")
SUITE = re.compile(r"Run Test Suite: (res://\S+)")
SUITE_TIME = re.compile(r"Statistics: .*\| (?:PASSED|FAILED) (.+)$")
BYTES_PER_SECOND = 20000.0   # an untimed file: its size in bytes over this, in seconds


def test_files(paths):
    """Every *_test.gd under `paths` (relative to legion/; default: tests), as res:// paths."""
    out = []
    for p in paths or ["tests"]:
        full = os.path.join(GAME, p)
        if os.path.isfile(full):
            out.append(full)
            continue
        for dirpath, _dirs, files in os.walk(full):
            for f in files:
                if f.endswith("_test.gd"):
                    out.append(os.path.join(dirpath, f))
    return sorted(set(out))


def _seconds(text):
    """gdUnit's "6min 31s 93ms" as seconds."""
    total = 0.0
    for v, unit in re.findall(r"(\d+)(min|ms|s)", text):
        total += int(v) * (60 if unit == "min" else 0.001 if unit == "ms" else 1)
    return total


def load_timings():
    try:
        with open(TIMINGS) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return {}


def deal(files, n, timings):
    """Longest first onto the lightest shard (longest-processing-time first)."""
    cost = {f: float(timings.get(res_path(f), os.path.getsize(f) / BYTES_PER_SECOND)) for f in files}
    shards = [[] for _ in range(n)]
    load = [0.0] * n
    for f in sorted(files, key=lambda x: cost[x], reverse=True):
        i = load.index(min(load))
        shards[i].append(f)
        load[i] += cost[f]
    return [s for s in shards if s]


def res_path(f):
    return "res://" + os.path.relpath(f, GAME).replace(os.sep, "/")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="*", help="folders or files under legion/ (default: tests)")
    ap.add_argument("--shards", type=int, default=4)
    ap.add_argument("--godot", default=GODOT)
    ap.add_argument("--out", default=None, help="folder for shard logs and homes")
    ap.add_argument("--timeout", type=int, default=1500, help="seconds before a shard is stopped")
    a = ap.parse_args()
    files = test_files(a.paths)
    if not files:
        print("no test files found")
        return 1
    out = a.out or tempfile.mkdtemp(prefix="legion-tests-")
    os.makedirs(out, exist_ok=True)
    timings = load_timings()
    shards = deal(files, max(1, a.shards), timings)
    procs = []
    t0 = time.time()
    for i, shard in enumerate(shards):
        home = os.path.join(out, "home%d" % i)
        os.makedirs(home, exist_ok=True)
        env = dict(os.environ, HOME=home)
        args = [a.godot, "--headless", "--path", GAME, "-s", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
        for f in shard:
            args += ["-a", res_path(f)]
        # gdUnit reads an absolute -rd path ("/private/tmp/...") as res:// relative, so reports landed inside the game
        # folder (legion/private/tmp/...). user:// is this shard's own HOME, under --out.
        args += ["--ignoreHeadlessMode", "-c", "-rd", "user://reports"]
        log = open(os.path.join(out, "shard%d.log" % i), "w")
        procs.append((i, len(shard), subprocess.Popen(args, cwd=GAME, env=env, stdout=log, stderr=subprocess.STDOUT), log))
    print("%d test files in %d shards; logs in %s" % (len(files), len(procs), out))
    total = [0, 0, 0]
    failed_lines = []
    ok = True
    for i, nfiles, p, log in procs:
        try:
            p.wait(timeout=max(1, a.timeout - (time.time() - t0)))
        except subprocess.TimeoutExpired:
            p.kill()
            ok = False
            print("shard %d: stopped after %d s (did not finish)" % (i, a.timeout))
        log.close()
        text = ANSI.sub("", open(os.path.join(out, "shard%d.log" % i), errors="replace").read())
        m = SUMMARY.findall(text)
        if not m:
            ok = False
            print("shard %d (%d files): no summary (exit %s)" % (i, nfiles, p.returncode))
            continue
        cases, errors, failures = (int(x) for x in m[-1])
        total[0] += cases
        total[1] += errors
        total[2] += failures
        failed_lines += [ln.strip() for ln in text.splitlines() if "res://" in ln and " FAILED" in ln]
        cur = None
        for ln in text.splitlines():
            m1 = SUITE.search(ln)
            if m1:
                cur = m1.group(1)
                continue
            m2 = SUITE_TIME.search(ln)
            if m2 and cur:
                timings[cur] = round(_seconds(m2.group(1)), 2)
                cur = None
        print("shard %d (%d files): %d tests, %d errors, %d failures" % (i, nfiles, cases, errors, failures))
    with open(TIMINGS, "w") as fh:
        json.dump(dict(sorted(timings.items())), fh, indent=0)
        fh.write("\n")
    print("TOTAL: %d tests, %d errors, %d failures in %.0f s" % (total[0], total[1], total[2], time.time() - t0))
    for ln in failed_lines:
        print("  " + ln)
    return 0 if ok and total[1] == 0 and total[2] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
