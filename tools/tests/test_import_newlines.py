"""Newlines in card text, and the two Domain Tesseracts' Ongoing lists with their 13 retired versions (the sheet of
2026-12-10 (b), design/card-database-update-2026-12-10b.md).

Run from the repo root:  python3 -I -X utf8 -m unittest discover -s tools/tests -p "test_import_newlines.py"
"""
import os
import sys
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import import_cards as ic  # noqa: E402

SHEET = "RLDB Master - Card Database (2026-12-10b).csv"
DELETED = [237, 238, 239, 240, 241, 242, 243, 245, 246, 247, 248, 249, 250]


class NewlineTest(unittest.TestCase):
    def test_a_literal_backslash_n_and_its_line_break_are_one_newline(self):
        self.assertEqual(ic.newline_cell("A:\\n\n● B.\\n\n● C.\\n\n"), "A:\n● B.\n● C.")

    def test_a_literal_backslash_n_alone_or_a_real_line_break_alone_is_a_newline(self):
        self.assertEqual(ic.newline_cell("A.\\nB."), "A.\nB.")
        self.assertEqual(ic.newline_cell("A. \r\nB."), "A.\nB.")

    def test_text_without_line_breaks_is_unchanged(self):
        self.assertEqual(ic.newline_cell("Draw a card."), "Draw a card.")

    def test_no_card_text_keeps_a_literal_backslash_n(self):
        for c in ic.build()["cards"]:
            for k in ("condition", "on_summon", "on_field", "start_turn", "once_per_turn", "ongoing", "on_destruction",
                      "transform", "description", "material"):
                self.assertNotIn("\\n", c.get(k, ""), (c["id"], k))
                self.assertFalse(c.get(k, "").endswith("\n"), (c["id"], k))


class TesseractSheetTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cards = {c["id"]: c for c in ic.build(os.path.join(ic.SRC, SHEET))["cards"]}

    def test_the_versions_are_gone_and_retired_to_their_base(self):
        for i in DELETED:
            self.assertNotIn(i, self.cards)
            self.assertIn(ic.RETIRED_IDS[i], (236, 244))
        self.assertEqual(sorted(ic.RETIRED_IDS), DELETED)

    def test_the_bases_have_one_ongoing_list_and_no_transformation(self):
        for cid, first, n in ((236, "If you have 2 or more Units of the following Types", 7),
                              (244, "If you have 2 or more Units of the following Races", 6)):
            c = self.cards[cid]
            lines = c["ongoing"].split("\n")
            self.assertTrue(lines[0].startswith(first), cid)
            self.assertEqual(len(lines), 1 + n, cid)
            self.assertTrue(all(l.startswith("● ") for l in lines[1:]), cid)
            self.assertEqual((c["transform"], c["transforms_into"], c["transform_options"]), ("", None, []))
            self.assertEqual(c["description"], c["ongoing"])
        self.assertIn("● FIRE: Once per turn: you can make your opponent take -6 HP Damage, then you Heal +6 HP.",
                      self.cards[236]["ongoing"])
        self.assertIn("● GOD: Once per turn: you can take -10 HP Damage to make a Unit gain +10 ATK.", self.cards[244]["ongoing"])
        self.assertIn("-10HP Damage", self.cards[244]["source"]["raw"]["[On Field] Ongoing"])   # the sheet's cell, kept

    def test_the_deleted_ids_are_reported_as_retired_not_refused(self):
        old = list(self.cards.values()) + [dict(self.cards[236], id=i) for i in DELETED]
        lines = ic.report(old, list(self.cards.values()))
        self.assertFalse(any(l.startswith("REMOVED") for l in lines), lines)
        self.assertTrue(any(l.startswith("RETIRED") for l in lines), lines)


if __name__ == "__main__":
    unittest.main()
