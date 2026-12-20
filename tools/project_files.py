#!/usr/bin/env python3
"""The project's folders and card files, shared by the card tools (import_cards, card_test_manifest, card_ledger,
campaign_decks). Python standard library only.

    python3 -I tools/project_files.py        # prints the folders

From another tool (`python -I` leaves the tools folder off the path, so it is added first):

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import project_files
"""
import csv
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "legion")                         # the Godot project
DATA = os.path.join(GAME, "data")
CARDS_JSON = os.path.join(DATA, "cards.json")
SOURCES = os.path.join(ROOT, "rules", "sources")            # the dated card sheets: never edited once kept


def read_json(path):
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def read_cards():
    """The card definitions of legion/data/cards.json, in file order."""
    return read_json(CARDS_JSON)["cards"]


def read_sheet(path):
    """The rows of an exported sheet (CSV, with or without a byte order mark) as dicts by column name."""
    with open(path, encoding="utf-8-sig", newline="") as fh:
        return list(csv.DictReader(fh))


def write_text(path, text):
    """Writes `text` as UTF-8 with LF line ends. The old file stays whole until the new one is complete."""
    tmp = path + ".tmp"
    try:
        with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def main(argv):
    if argv[:1] in (["-h"], ["--help"]):
        print(__doc__)
        return 0
    for name in ("ROOT", "GAME", "DATA", "CARDS_JSON", "SOURCES"):
        print("%-10s %s" % (name, globals()[name]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
