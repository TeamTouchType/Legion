#!/usr/bin/env python3
"""Where the Godot 4.7.2 program is: the one place every tool asks, so a Godot upgrade is one edit here.

Order: the GODOT environment variable (a file), then the usual place on this system, then `godot` on PATH.

    python3 -I tools/godot_path.py           # prints the program, exit 1 when none is found
    python3 -I tools/godot_path.py --app     # the macOS bundle (/Applications/Godot.app), for `open -a`

From another tool: `import godot_path; godot_path.find()` (the tools folder is first on the path of a script run from it).
"""
import argparse
import os
import shutil
import sys

# Where Godot 4.7.2 is installed: edit here when it moves or the version changes.
MACOS_APP = "/Applications/Godot.app"
WINDOWS_CONSOLE = os.path.join("Downloads", "Godot_v4.7.2-stable_win64.exe", "Godot_v4.7.2-stable_win64_console.exe")


def candidates():
    """Program paths to try after the GODOT variable, best first."""
    home = os.path.expanduser("~")
    if sys.platform == "darwin":
        yield os.path.join(MACOS_APP, "Contents", "MacOS", "Godot")
    elif os.name == "nt":
        yield os.path.join(home, WINDOWS_CONSOLE)
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            yield found


def find(override=None):
    """The Godot program as a path: `override` (a --godot argument) if given, else the GODOT variable, else the first
    candidate that exists. Returns the first guess even when nothing exists, so a message can name it."""
    if override:
        return override
    env = os.environ.get("GODOT")
    if env:
        return env
    guesses = list(candidates())
    for g in guesses:
        if os.path.exists(g):
            return g
    return guesses[0] if guesses else "godot"


def app_bundle(program=None):
    """The .app folder around a macOS Godot program (.../Godot.app/Contents/MacOS/Godot), or None for any other path."""
    program = program or find()
    parts = os.path.normpath(program).split(os.sep)
    for i, part in enumerate(parts):
        if part.endswith(".app"):
            return os.sep.join(parts[:i + 1]) or os.sep
    return None


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--app", action="store_true", help="print the macOS .app bundle instead of the program")
    a = ap.parse_args(argv)
    path = find()
    if a.app:
        path = app_bundle(path) or ""
    if not path or not os.path.exists(path):
        print("Godot not found (looked at %s); set GODOT to the program." % (path or "the .app bundle"), file=sys.stderr)
        return 1
    print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
