#!/usr/bin/env python3
"""Run Legion's whole gdUnit4 suite split across several headless Godot processes at once.

Each shard is fully isolated:
  * its own HOME, new for every run even when --out is used again, so Godot's user:// (decks, series saves, campaign
    run, gems, audio test settings) starts empty and no two shards ever touch the same file (nor the owner's real
    saves);
  * its own gdUnit report folder.
Test files are dealt to shards longest first, by each file's run time on the last run (TIMINGS, written after
every run; a file never timed counts by its size), so the shards finish close together. Network tests take free ports from
NetTestPorts (legion/tests/unit/net/net_test_ports.gd), so they run in any shard, and beside another run. Shard logs and
a combined summary go to --out (default: a temp folder).

Usage, from the repo root:
  python3 -I tools/run_tests_parallel.py                 # every test under legion/tests
  python3 -I tools/run_tests_parallel.py --shards 6
  python3 -I tools/run_tests_parallel.py tests/unit/rules tests/unit/ui     # only these folders / files
Exit status 1 when any test failed or a shard did not finish. Observations only: it reports what gdUnit says.

Engine errors do not fail a test in gdUnit, so the runner also counts, per suite, the lines the engine printed while the
suite ran: "SCRIPT ERROR" lines, "Lambda capture ... was freed" lines (a callback whose object was freed) and any other
"ERROR:" line. The suites that have some and the totals are printed after the summary. They are counted, not judged:
they do not change the exit status. --errors-json FILE keeps the counts, for comparing one run with another.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_path  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "legion")
GODOT = godot_path.find()
# gdUnit reads a report folder given as an absolute path ("/private/tmp/...") as relative to res://, so the reports of
# several runs once landed inside the game folder (legion/private/tmp/...) and were exported with the game. user:// is
# each shard's own HOME, under --out.
REPORT_DIR = "user://reports"
ANSI = re.compile(r"\x1b\[[0-9;]*m")
SUMMARY = re.compile(r"Overall Summary: (\d+) test cases \| (\d+) errors \| (\d+) failures")
TIMINGS = os.path.join(ROOT, "tools", "test_timings.json")
SUITE = re.compile(r"Run Test Suite: (res://\S+)")
SUITE_TIME = re.compile(r"Statistics: .*\| (?:PASSED|FAILED) (.+)$")
LAMBDA_FREED = re.compile(r"Lambda capture at index \d+ was freed")
EXIT_NOISE = ("still in use at exit", "leaked", "ObjectDB instances")   # printed once when the process ends
BYTES_PER_SECOND = 20000.0   # an untimed file: its size in bytes over this, in seconds


def count_engine_errors(text):
    """{suite: [script errors, freed lambda captures, other ERROR lines]} for the suites of one shard's log with any."""
    counts = {}
    cur = None
    for ln in text.splitlines():
        m = SUITE.search(ln)
        if m:
            cur = m.group(1)
            continue
        if cur is None or any(n in ln for n in EXIT_NOISE):
            continue
        if ln.startswith("SCRIPT ERROR"):
            kind = 0
        elif LAMBDA_FREED.search(ln):
            kind = 1
        elif ln.startswith("ERROR:"):
            kind = 2
        else:
            continue
        counts.setdefault(cur, [0, 0, 0])[kind] += 1
    return counts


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


def default_shards():
    """Ten on a 16-core Mac: the rest stays free for the editor, the game and other runs."""
    return max(2, min(10, (os.cpu_count() or 4) - 6))


def deal(files, n, timings):
    """Longest first onto the lightest shard (longest-processing-time first)."""
    cost = {f: float(timings.get(res_path(f), os.path.getsize(f) / BYTES_PER_SECOND)) for f in files}
    shards = [[] for _ in range(n)]
    load = [0.0] * n
    for f in sorted(files, key=cost.get, reverse=True):
        i = load.index(min(load))
        shards[i].append(f)
        load[i] += cost[f]
    return [s for s in shards if s]


def save_timings(new):
    """Merges `new` into TIMINGS as it is now (another run may have written it meanwhile), in one step."""
    timings = load_timings()
    timings.update(new)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(TIMINGS), prefix=".test_timings-")
    with os.fdopen(fd, "w") as fh:
        json.dump(dict(sorted(timings.items())), fh, indent=0)
        fh.write("\n")
    os.chmod(tmp, 0o644)
    os.replace(tmp, TIMINGS)


def shard_command(godot, files):
    """The command line of one shard: gdUnit on `files`, reports in REPORT_DIR (never a path that can fall inside res://)."""
    args = [godot, "--headless", "--path", GAME, "-s", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for f in files:
        args += ["-a", res_path(f)]
    return args + ["--ignoreHeadlessMode", "-c", "-rd", REPORT_DIR]


def res_path(f):
    return "res://" + os.path.relpath(f, GAME).replace(os.sep, "/")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="*", help="folders or files under legion/ (default: tests)")
    ap.add_argument("--shards", type=int, default=default_shards(), help="default here: %(default)s")
    ap.add_argument("--godot", default=GODOT)
    ap.add_argument("--out", default=None, help="folder for shard logs and homes")
    ap.add_argument("--errors-json", default=None, help="write the engine error counts per suite here")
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
        home = tempfile.mkdtemp(prefix="home%d-" % i, dir=out)
        env = dict(os.environ, HOME=home)
        args = shard_command(a.godot, shard)
        log = open(os.path.join(out, "shard%d.log" % i), "w")
        procs.append((i, len(shard), subprocess.Popen(args, cwd=GAME, env=env, stdout=log, stderr=subprocess.STDOUT), log))
    print("%d test files in %d shards; logs in %s" % (len(files), len(procs), out))
    total = [0, 0, 0]
    measured = {}
    failed_lines = []
    engine_errors = {}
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
        engine_errors.update(count_engine_errors(text))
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
                measured[cur] = round(_seconds(m2.group(1)), 2)
                cur = None
        print("shard %d (%d files): %d tests, %d errors, %d failures" % (i, nfiles, cases, errors, failures))
    save_timings(measured)
    print("TOTAL: %d tests, %d errors, %d failures in %.0f s" % (total[0], total[1], total[2], time.time() - t0))
    for ln in failed_lines:
        print("  " + ln)
    if engine_errors:
        sums = [sum(c[k] for c in engine_errors.values()) for k in range(3)]
        print("ENGINE ERRORS (not failures): %d script errors, %d freed lambda captures, %d other, in %d suites"
              % (sums[0], sums[1], sums[2], len(engine_errors)))
        for suite, c in sorted(engine_errors.items(), key=lambda kv: (-sum(kv[1]), kv[0])):
            print("  %3d script  %3d lambda  %3d other  %s" % (c[0], c[1], c[2], suite))
    else:
        print("ENGINE ERRORS: none")
    if a.errors_json:
        with open(a.errors_json, "w") as fh:
            json.dump(dict(sorted(engine_errors.items())), fh, indent=1)
            fh.write("\n")
    return 0 if ok and total[1] == 0 and total[2] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
