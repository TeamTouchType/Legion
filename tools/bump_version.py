"""Set Legion's build version everywhere it is written (owner, 3 Dec 2026: used by the build-and-release skill).

    python3 -I tools/bump_version.py            # next patch: 0.8.4 -> 0.8.5
    python3 -I tools/bump_version.py 0.9.0      # an exact version
    python3 -I tools/bump_version.py --show     # print the current version only

Writes config/version in legion/project.godot, application/short_version and application/version of the macOS
preset in legion/export_presets.cfg (the .app's Info.plist), and the expected version in
legion/tests/unit/ui/main_menu_identity_test.gd. Every file must hold the current version exactly where
expected, or nothing is written.
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT = "legion/project.godot"
PRESETS = "legion/export_presets.cfg"
IDENTITY_TEST = "legion/tests/unit/ui/main_menu_identity_test.gd"
VERSION_RE = re.compile(r"\d+\.\d+\.\d+")


def current(root=ROOT):
    """The version in config/version of legion/project.godot."""
    with open(os.path.join(root, PROJECT), encoding="utf-8") as f:
        m = re.search(r'^config/version="([^"]+)"', f.read(), re.M)
    if not m:
        raise ValueError("no config/version in " + PROJECT)
    return m.group(1)


def next_patch(ver):
    """0.8.4 -> 0.8.5."""
    if not VERSION_RE.fullmatch(ver):
        raise ValueError("version %r is not MAJOR.MINOR.PATCH" % ver)
    major, minor, patch = ver.split(".")
    return "%s.%s.%d" % (major, minor, int(patch) + 1)


def edits(old, new):
    """(file, old text, new text, expected count) for every place the version is written."""
    return [
        (PROJECT, 'config/version="%s"' % old, 'config/version="%s"' % new, 1),
        (PRESETS, 'application/short_version="%s"' % old, 'application/short_version="%s"' % new, 1),
        (PRESETS, 'application/version="%s"' % old, 'application/version="%s"' % new, 1),
        (IDENTITY_TEST, '"%s"' % old, '"%s"' % new, 2),
        (IDENTITY_TEST, '"v%s"' % old, '"v%s"' % new, 1),   # the menu footer "v<version>" (6 Dec 2026)
    ]


def bump(new, root=ROOT):
    """Writes `new` everywhere. Checks every file first; raises ValueError (writing nothing) on a mismatch."""
    old = current(root)
    if not VERSION_RE.fullmatch(new):
        raise ValueError("version %r is not MAJOR.MINOR.PATCH" % new)
    if new == old:
        raise ValueError("the version is already %s" % old)
    texts = {}
    for path, a, _, n in edits(old, new):
        if path not in texts:
            with open(os.path.join(root, path), encoding="utf-8", newline="") as f:
                texts[path] = f.read()
        found = texts[path].count(a)
        if found != n:
            raise ValueError("%s holds %r %d times, expected %d; nothing written" % (path, a, found, n))
    for path, a, b, _ in edits(old, new):
        texts[path] = texts[path].replace(a, b)
    for path, text in texts.items():
        with open(os.path.join(root, path), "w", encoding="utf-8", newline="") as f:
            f.write(text)
    return old


def main():
    args = sys.argv[1:]
    if args == ["--show"]:
        print(current())
        return
    if len(args) > 1:
        sys.exit(__doc__)
    try:
        new = args[0] if args else next_patch(current())
        old = bump(new)
    except ValueError as e:
        sys.exit("FAILED: %s" % e)
    print("Version %s -> %s (%s, %s, %s)" % (old, new, PROJECT, PRESETS, IDENTITY_TEST))


if __name__ == "__main__":
    main()
