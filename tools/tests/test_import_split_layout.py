"""The 2026-12-03 split sheet layout: On Activation / [On Field] timings / On Leave / Tribute Materials.

Run from the repo root:  python -I -m unittest tools/tests/test_import_split_layout.py -v
"""
import os
import sys
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import import_cards as ic  # noqa: E402

SPLIT_SHEET = "RLDB Master - Card Database (2026-12-03).csv"


class SplitLayoutTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.by_id = {c["id"]: c for c in ic.build(os.path.join(ic.SRC, SPLIT_SHEET))["cards"]}

    def test_fusion_materials_come_from_tribute_materials_not_condition(self):
        bahatia = self.by_id[141]
        self.assertEqual(bahatia["material"], "2 Units that are either Physical, Light or Dark")
        self.assertEqual(bahatia["condition"], "")

    def test_on_field_timings_stay_apart_and_join_into_on_field(self):
        neva = self.by_id[161]
        self.assertEqual(neva["start_turn"], "Apply 1 Shield to this Unit.")   # 2026-12-09: Eternal is called Shield
        self.assertTrue(neva["once_per_turn"].startswith("You can Exhaust this Unit"))
        self.assertEqual(neva["ongoing"], "This Unit cannot be Sacrificed or Tributed.")
        self.assertEqual(neva["on_field"], " ".join([neva["start_turn"], neva["once_per_turn"], neva["ongoing"]]))

    def test_on_activation_is_the_spell_and_trap_effect(self):
        self.assertEqual(self.by_id[84]["on_summon"], "Destroy a Unit with 14 DEF or less.")
        self.assertEqual(self.by_id[46]["condition"], "If your opponent has 3 or more Units and declares an Attack:")

    def test_on_leave_fills_on_destruction(self):
        self.assertEqual(self.by_id[101]["on_destruction"], "If this Spell leaves the Field: Exhaust this Spell.")

    def test_statuses_and_tags_are_lists(self):
        crab = self.by_id[233]
        self.assertEqual(crab["statuses"], ["Pierce", "Medic"])
        self.assertEqual(self.by_id[135]["tags"], ["Protected"])

    def test_transformed_forms_keep_their_chain(self):
        self.assertEqual(self.by_id[199]["transforms_into"], 200)
        self.assertEqual(self.by_id[229]["transforms_into"], 232)

    def test_active_source_uses_the_split_layout(self):
        # 3 Dec 2026: later pins (e.g. "(2026-12-03b)") keep the split columns; the exact file name is not the point.
        with open(os.path.join(ic.SRC, ic.CARD_SOURCE), encoding="utf-8") as f:
            header = f.readline()
        self.assertGreaterEqual(ic.CARD_SOURCE, SPLIT_SHEET)
        self.assertIn("On Activation", header)
        self.assertIn("[On Field] Once per turn", header)


if __name__ == "__main__":
    unittest.main()
