#!/usr/bin/env python3
"""Check that every GDScript file of the project compiles, and count the engine's warnings by kind and folder.

Runs legion/tests/tools/load_all.gd (it loads every .gd under src and tests) and reads the engine's own output:
  * errors: a plain headless run; every "SCRIPT ERROR" is listed. A run without the final DONE line is a failure too
    (a crash would otherwise look like a clean result). Godot's own exit code is never trusted: it is 0 even when the
    script it was told to run does not exist.
  * warnings (--warnings): a second run on a copy of the project whose project.godot turns every script warning on, so
    the real project.godot is never touched. inferred_declaration stays off: it flags every `:=`, which is our style.

Each run has an empty HOME of its own: the player's files are never read or written.

Usage, from anywhere:
  python3 -I tools/check_scripts.py                                  # errors only, a few seconds
  python3 -I tools/check_scripts.py --warnings                       # and a table of warnings per folder
  python3 -I tools/check_scripts.py --warnings --json now.json       # keep the counts
  python3 -I tools/check_scripts.py --warnings --compare old.json    # what changed since those counts
  python3 -I tools/check_scripts.py --project /path/to/copy          # another copy of the project
Exit status 1 when a script does not compile or a run did not finish. Warnings never change it: they are counted, not
judged.
"""
import argparse
import collections
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_path  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = godot_path.find()
DRIVER = os.path.join("tests", "tools", "load_all.gd")
DONE = re.compile(r"^DONE (\d+) of (\d+) scripts, (\d+) failed$", re.M)
PLACE = re.compile(r"\((res://[^)]+?):(\d+)\)")
# Project folders the copy for the warning run leaves out.
SKIP = {"reports", "private", "production", ".DS_Store"}

# The engine prints a warning's text, not its name. First match wins.
KINDS = [
    ("unassigned_variable_op_assign", r"compound-assignment"),
    ("unassigned_variable", r"before being assigned"),
    ("unused_variable", r"^The local variable .* declared but never used"),
    ("unused_local_constant", r"^The local constant .* declared but never used"),
    ("unused_private_class_variable", r"^The class variable .* declared but never used"),
    ("unused_parameter", r"^The parameter .* never used in the function"),
    ("unused_signal", r"^The signal .* declared but never"),
    ("shadowed_variable_base_class", r"shadowing an already-declared .* in the base class"),
    ("shadowed_variable", r"shadowing an already-declared"),
    ("shadowed_global_identifier", r"has the same name as a"),
    ("unreachable_code", r"^Unreachable code"),
    ("unreachable_pattern", r"^Unreachable pattern"),
    ("standalone_expression", r"^Standalone expression"),
    ("standalone_ternary", r"^Standalone ternary"),
    ("incompatible_ternary", r"ternary operator are not mutually compatible"),
    ("untyped_declaration", r"has no static (return )?type"),
    ("unsafe_property_access", r"^The property .* is not present on the inferred type"),
    ("unsafe_method_access", r"^The method .* is not present on the inferred type"),
    ("unsafe_cast", r"^Casting .* is unsafe"),
    ("unsafe_call_argument", r"requires the subtype"),
    ("unsafe_void_return", r"returns? .*void"),
    ("integer_division", r"^Integer division"),
    ("return_value_discarded", r"discarded"),
    ("static_called_on_instance", r"is a static function but was called from an instance"),
    ("redundant_await", r'"await" keyword is unnecessary'),
    ("missing_await", r'"await" keyword might be desired'),
    ("narrowing_conversion", r"^Narrowing conversion"),
    ("int_as_enum_without_match", r"no enum member has matching value"),
    ("int_as_enum_without_cast", r"Integer used when an enum value is expected"),
    ("enum_variable_without_default", r"enum type .* default value"),
    ("confusable_identifier", r"misleading characters"),
    ("confusable_local_declaration", r"declared below in the parent block"),
    ("confusable_local_usage", r"will be shadowed below in the block"),
    ("confusable_capture_reassignment", r"Reassigning lambda capture"),
    ("confusable_temporary_modification", r"temporary"),
    ("inference_on_variant", r"typed as Variant"),
    ("assert_always_true", r"always.* true"),
    ("assert_always_false", r"always.* false"),
]
KINDS = [(name, re.compile(pattern)) for name, pattern in KINDS]


def kind_of(text):
    for name, pattern in KINDS:
        if pattern.search(text):
            return name
    return "other"


def warning_names():
    return [name for name, _pattern in KINDS] + [
        "missing_tool", "redundant_static_unload", "empty_file", "deprecated_keyword", "native_method_override",
        "get_node_default_without_onready", "onready_with_export", "property_used_as_function",
        "constant_used_as_function", "function_used_as_property"]


def run(godot, project, home, debug, timeout):
    """One load-all run: (output, DONE counts or None)."""
    args = [godot, "--headless"] + (["-d"] if debug else []) + ["--path", project, "-s", "res://" + DRIVER.replace(os.sep, "/")]
    try:
        # With -d a script error stops at the debugger's prompt: "c" goes on.
        p = subprocess.run(args, env=dict(os.environ, HOME=home), input="c\n" * 5000, text=True, errors="replace",
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        text = p.stdout
    except subprocess.TimeoutExpired as e:
        raw = e.stdout or b""
        text = raw if isinstance(raw, str) else raw.decode(errors="replace")
    m = DONE.search(text)
    return text, tuple(int(x) for x in m.groups()) if m else None


def messages(text, label):
    """Every `label`: message of the engine with the script and line it names: [(message, path, line)]."""
    out = []
    lines = text.splitlines()
    for i, ln in enumerate(lines):
        at = ln.find(label + ": ")
        if at == -1 or ln[:at].strip(" \t") not in ("", "debug>"):
            continue
        place = PLACE.search(lines[i + 1]) if i + 1 < len(lines) else None
        out.append((ln[at + len(label) + 2:].strip(), place.group(1) if place else "", int(place.group(2)) if place else 0))
    return out


def folder_of(path):
    """The folder a warning counts under: src/ui/fx, src/core, tests/unit ... (two levels, three under src/ui)."""
    parts = path.replace("res://", "").split("/")[:-1]
    return "/".join(parts[:3 if parts[:2] == ["src", "ui"] else 2])


def warned_copy(project, where):
    """A copy of `project` with every script warning at "warn"."""
    copy = os.path.join(where, "project")
    os.mkdir(copy)
    for name in os.listdir(project):
        if name in SKIP:
            continue
        src, dst = os.path.join(project, name), os.path.join(copy, name)
        if sys.platform == "darwin" and subprocess.run(["cp", "-cR", src, dst], stderr=subprocess.DEVNULL).returncode == 0:
            continue   # a copy-on-write clone: no disk space and no time
        if os.path.isdir(src):
            shutil.copytree(src, dst, dirs_exist_ok=True)
        else:
            shutil.copy2(src, dst)
    cfg = os.path.join(copy, "project.godot")
    with open(cfg) as fh:
        text = fh.read()
    text = re.sub(r"(?m)^gdscript/warnings/.*\n", "", text)
    levels = "".join("gdscript/warnings/%s=1\n" % n for n in warning_names())
    if re.search(r"(?m)^\[debug\]$", text):
        text = re.sub(r"(?m)^\[debug\]$", lambda _m: "[debug]\n\n" + levels, text, count=1)
    else:
        text += "\n[debug]\n\n" + levels
    with open(cfg, "w") as fh:
        fh.write(text)
    return copy


def table(counts):
    """Markdown: kinds down, folders across would be too wide, so one row per folder and kind, then totals."""
    kinds = collections.Counter()
    for by_kind in counts.values():
        kinds.update(by_kind)
    out = ["| Warning | Shipped (src without src/dev) | src/dev | tests |", "|---|---|---|---|"]
    for k, _n in sorted(kinds.items(), key=lambda kv: (-kv[1], kv[0])):
        dev = sum(c.get(k, 0) for f, c in counts.items() if f.startswith("src/dev"))
        tests = sum(c.get(k, 0) for f, c in counts.items() if f.startswith("tests"))
        out.append("| %s | %d | %d | %d |" % (k, kinds[k] - dev - tests, dev, tests))
    out += ["", "| Folder | Warnings | Most common |", "|---|---|---|"]
    for f in sorted(counts):
        c = collections.Counter(counts[f])
        out.append("| %s | %d | %s |" % (f, sum(c.values()), ", ".join("%s %d" % kv for kv in c.most_common(4))))
    return "\n".join(out)


def differences(old, new):
    """Every folder and kind whose count changed: ["src/core integer_division 12 -> 10"]."""
    out = []
    for f in sorted(set(old) | set(new)):
        for k in sorted(set(old.get(f, {})) | set(new.get(f, {}))):
            a, b = old.get(f, {}).get(k, 0), new.get(f, {}).get(k, 0)
            if a != b:
                out.append("%s %s %d -> %d" % (f, k, a, b))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--project", default=os.path.join(ROOT, "legion"))
    ap.add_argument("--godot", default=GODOT)
    ap.add_argument("--warnings", action="store_true", help="count warnings too (on a copy)")
    ap.add_argument("--json", help="write the warning counts here")
    ap.add_argument("--compare", help="warning counts written earlier with --json")
    ap.add_argument("--timeout", type=int, default=300, help="seconds before a run is stopped")
    a = ap.parse_args()
    project = os.path.abspath(a.project)
    ok = True
    with tempfile.TemporaryDirectory(prefix="legion-check-") as tmp:
        home = os.path.join(tmp, "home")
        os.mkdir(home)
        text, done = run(a.godot, project, home, False, a.timeout)
        errors = messages(text, "SCRIPT ERROR")
        for msg, path, line in errors:
            print("SCRIPT ERROR %s:%d  %s" % (path, line, msg))
        for path in re.findall(r"(?m)^LOAD FAILED (.+)$", text):
            print("DOES NOT LOAD %s" % path)
        if done is None:
            ok = False
            print("the load-all run did not finish (no DONE line); its last lines:")
            print("\n".join(text.splitlines()[-15:]))
        else:
            ok = not errors and done[2] == 0 and done[1] > 0
            print("%d of %d scripts load, %d script errors" % (done[0], done[1], len(errors)))
        if a.warnings or a.json or a.compare:
            text, done = run(a.godot, warned_copy(project, tmp), home, True, a.timeout)
            if done is None:
                print("the warning run did not finish (no DONE line); its last lines:")
                print("\n".join(text.splitlines()[-15:]))
                return 1
            counts = {}
            for msg, path, _line in messages(text, "WARNING"):
                if path.startswith("res://"):
                    by_kind = counts.setdefault(folder_of(path), {})
                    kind = kind_of(msg)
                    by_kind[kind] = by_kind.get(kind, 0) + 1
                    if kind == "other":
                        print("unnamed warning %s: %s" % (path, msg))
            if a.compare:
                with open(a.compare) as fh:
                    changed = differences(json.load(fh), counts)
                print("\n".join(changed) if changed else "no warning count changed")
            else:
                print(table(counts))
            if a.json:
                with open(a.json, "w") as fh:
                    json.dump(counts, fh, indent=1, sort_keys=True)
                    fh.write("\n")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
