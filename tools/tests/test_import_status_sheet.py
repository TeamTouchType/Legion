"""The owner's status sheet of 2026-12-09 and the Eternal -> Shield rename (design/card-database-update-2026-12-09.md).

Run from the repo root:  python -I -m unittest tools/tests/test_import_status_sheet.py -v
"""
import csv
import json
import os
import sys
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import import_cards as ic  # noqa: E402


class StatusSheetTest(unittest.TestCase):
    def test_status_texts_are_imported_verbatim_with_internal_keys(self):
        with open(os.path.join(ic.SRC, ic.STATUS_SOURCE), encoding="utf-8-sig", newline="") as fh:
            sheet = list(csv.DictReader(fh))
        # 2026-12-10 (b) #9: Reveal is no longer a status; the sheet's row is left out (STATUS_REMOVED).
        sheet = [r for r in sheet if r["id"] not in ic.STATUS_REMOVED]
        for legacy in (True, False):
            got = ic.build_statuses(legacy)
            self.assertEqual([s["source_text"] for s in got], [r["description"] for r in sheet])
            self.assertEqual([s["name"] for s in got], [r["name"] for r in sheet])
            self.assertNotIn("reveal", [s["key"] for s in got])
        keys = {s["id"]: s["key"] for s in ic.build_statuses()}
        self.assertEqual(keys["shield"], "eternal")
        with open(os.path.join(ic.OUT, "status_source.json"), encoding="utf-8") as fh:
            self.assertEqual(json.load(fh), ic.build_statuses(False))

    def test_eternal_reads_shield_in_card_texts_with_the_raw_cell_kept(self):
        cards = {c["id"]: c for c in ic.build()["cards"]}
        for c in cards.values():
            for k in ("condition", "on_summon", "on_field", "on_destruction", "transform", "description", "material"):
                self.assertNotIn("Eternal", c[k], (c["id"], k))
            self.assertNotIn("Eternal", c["statuses"], c["id"])
        # The sheet of 2026-12-03 still says Eternal; the later ones say Shield themselves.
        sheet = os.path.join(ic.SRC, "RLDB Master - Card Database (2026-12-03).csv")
        neva = {c["id"]: c for c in ic.build(sheet)["cards"]}[161]
        self.assertEqual(neva["start_turn"], "Apply 1 Shield to this Unit.")
        self.assertEqual(neva["source"]["raw"]["[On Field] Start of turn"], "Apply 1 Eternal to this Unit.")
        self.assertEqual(ic.status_wording("Eternal Strike, eternally"), "Shield Strike, eternally")


if __name__ == "__main__":
    unittest.main()
