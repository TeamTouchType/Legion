"""The card importer (tools/import_cards.py).

What a card said on a given day is checked against that day's sheet: the dated exports in rules/sources are kept and
never edited, so these tests do not change when the owner sends a new sheet. The sheet in use now is only checked for
what must hold for every sheet (ActiveSheetTest).

Run from the repo root:  python3 -I -X utf8 -m unittest discover -s tools/tests -p "test_import_cards.py"
"""
import contextlib
import csv
import io
import json
import os
import shutil
import sys
import tempfile
import unittest
from unittest import mock

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import import_cards as ic  # noqa: E402


def build_sheet(name):
    """{id: card} of one of the kept exports in rules/sources."""
    return {c["id"]: c for c in ic.build(os.path.join(ic.SRC, name))["cards"]}


def write_sheet(path, rows):
    with open(path, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


# The twenty IDs whose `condition` cell is the editorial literal `temp` (2026-10-17 and 2026-10-18).
# The first 18 October export: still the old layout (temp cells, ambiguous Spirit wording).
FIRST_18 = "RLDB Master - Card Database (2026-10-18).csv"
TEMP_IDS = {6, 9, 15, 25, 30, 32, 34, 35, 36, 37, 39, 69, 72, 76, 78, 100, 162, 156, 62, 63}
# The previous pinned export (CD - JB edit, 2026-11-10): still the old mechanic words, the "inspired"
# working names and the cells the 2026-11-17 sheet fixed itself. Its build must keep working.
SHEET_11_10 = "RLDB Master - Card Database (2026-11-10).csv"
# The export the dated expectations below were written for: the first one with the new mechanic words.
SHEET_11_17 = "RLDB Master - Card Database (2026-11-17).csv"
# 2026-11-17: every Spirit Unit's summon requirement also says it is Exhausted when it leaves the Field.
SPIRIT_CONDITION_11_17 = ("Exhaust Units from Spent whose combined Cost equals this Unit's Cost. "
                          "When this card leaves the Field, it is Exhausted.")


class ActiveSheetTest(unittest.TestCase):
    """The sheet the game is built from now: only what every sheet must satisfy, never one card's text or numbers."""

    @classmethod
    def setUpClass(cls):
        cls.data = ic.build()
        cls.by_id = {c["id"]: c for c in cls.data["cards"]}

    def test_reads_the_dated_source_with_the_pinned_hash(self):
        path = os.path.join(ic.SRC, ic.CARD_SOURCE)
        self.assertEqual(ic.sha256(path), ic.CARD_SOURCE_SHA256)
        self.assertNotIn(ic.CARD_SOURCE, ic.PREVIOUS_SOURCES)
        for old in ic.PREVIOUS_SOURCES:
            self.assertTrue(os.path.exists(os.path.join(ic.SRC, old)), old)
        for c in self.data["cards"]:
            self.assertEqual(c["source"]["file"], ic.CARD_SOURCE)

    def test_no_id_is_repeated_or_lost(self):
        # Saved decks and series refer to cards by id: one may only disappear when it is declared retired.
        self.assertEqual(len(self.by_id), len(self.data["cards"]))
        before = set(build_sheet(ic.PREVIOUS_SOURCES[0])) | set(build_sheet(SHEET_11_17))
        self.assertEqual(before - set(self.by_id) - set(ic.RETIRED_IDS), set())

    def test_names_types_and_texts_are_clean(self):
        names = [c["name"] for c in self.data["cards"] if c["category"] != "basic_unit"]
        self.assertEqual(len(names), len(set(names)), "two cards share a display name")
        for c in self.data["cards"]:
            self.assertNotIn(c["type"], ("Heavenly", "Necrotic"), c["id"])
            self.assertNotEqual(c["condition"].strip().lower(), "temp", c["id"])
            self.assertIn("transform", c)
            self.assertIn("transforms_into", c)
            for k in ("condition", "on_summon", "on_field", "on_destruction"):
                self.assertFalse(c[k][:1].islower(), (c["id"], k))
                self.assertEqual(c[k], c[k].strip(), (c["id"], k))
            if c["category"] != "basic_unit":      # a card may have nothing but its Transform text
                self.assertTrue(c["description"] or c["transform"], c["id"])
            if c["category"] in ("fusion", "arcane", "spirit") and c["condition"]:
                self.assertNotIn(c["condition"], c["description"], c["id"])
        self.assertEqual(self.data["unassigned_source_notes"], [])

    def test_art_comes_from_the_last_sheet_that_has_its_columns(self):
        for cid, c in build_sheet("RLDB Master - Card Database (2026-10-20).csv").items():
            if cid in self.by_id:
                self.assertEqual(self.by_id[cid]["art"], c["art"], cid)

    def test_deterministic_and_committed_output_current(self):
        a = ic.serialise(ic.build())
        b = ic.serialise(ic.build())
        self.assertEqual(a, b)
        with open(os.path.join(ic.OUT, "cards.json"), encoding="utf-8", newline="") as f:
            self.assertEqual(f.read(), a, "legion/data/cards.json is stale; run tools/import_cards.py")
        json.loads(a)


class DatedSheetTest(unittest.TestCase):
    """What each migration did, on the exports it was made for: `by_id` is 2026-11-17, `prev` is 2026-11-10."""

    @classmethod
    def setUpClass(cls):
        cls.by_id = build_sheet(SHEET_11_17)
        cls.prev = build_sheet(SHEET_11_10)
        cls.data = {"cards": list(cls.by_id.values())}

    def test_temp_conditions_are_stripped_and_kept_as_provenance(self):
        # The standardised export dropped the editorial `temp` cells; an export that still carries
        # them (the 2026-10-17 / first 2026-10-18 layout) is stripped with provenance kept.
        for c in self.data["cards"]:
            self.assertNotEqual(c["condition"].strip().lower(), "temp", c["id"])
        old = build_sheet(FIRST_18)
        for cid in TEMP_IDS:
            self.assertEqual(old[cid]["condition"], "", cid)
            self.assertEqual(old[cid]["source"]["raw"]["condition"], "temp", cid)

    def test_populated_summon_fields_are_not_duplicated(self):
        self.assertEqual(self.by_id[63]["on_summon"], "You can apply Reveal to all Spells/Traps.")   # 2026-11-03
        self.assertEqual(self.by_id[63]["condition"], "")
        self.assertEqual(self.by_id[97]["on_summon"], "Apply 3 Cleanse and 3 Infiltrate to this Unit.")   # 2026-11-17
        self.assertEqual(self.by_id[97]["condition"], "")
        self.assertEqual(self.by_id[97]["description"].count("Apply 3 Cleanse"), 1)
        self.assertEqual(self.prev[97]["on_summon"], "Apply 3 Cleanse to this Unit.")   # the 2026-11-10 export
        self.assertEqual(self.by_id[63]["description"].count("apply Reveal"), 1)

    def test_legacy_condition_move_still_handles_an_empty_summon_cell(self):
        # A source that still stores the effect in `condition` (the old layout) is moved once.
        rows = ic.project_files.read_sheet(os.path.join(ic.SRC, SHEET_11_17))
        for r in rows:
            if r["id"] == "97":
                r["condition"], r["On Summon/Play"] = "Apply 3 Cleanse to this Unit.", ""
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "sheet.csv")
            write_sheet(path, rows)
            c = {x["id"]: x for x in ic.build(path)["cards"]}[97]
        self.assertEqual(c["on_summon"], "Apply 3 Cleanse to this Unit.")
        self.assertEqual(c["condition"], "")

    def test_unique_stable_ids(self):
        ids = [c["id"] for c in self.data["cards"]]
        # 189-191 arrived on 2026-11-03, 192-197 on 2026-11-10, 198-203 on 2026-11-17
        self.assertEqual(len(ids), 203)
        self.assertEqual(len(set(ids)), 203)
        self.assertEqual(set(ids), set(range(1, 204)))
        self.assertEqual(set(self.prev), set(range(1, 198)))   # the older export keeps its own ids

    def test_new_cards_of_2026_10_18(self):
        # 2026-11-17: Drako became an Arcane (Rune) Unit and Fence a plain Unit.
        expect = {184: ("Counter Transmutation", "trap"), 185: ("Drako, Councillor of The Order", "arcane"),
                  186: ("Bronze Salaman", "arcane"), 187: ("Fence of the Marked Claw", "unit"),
                  188: ("Necro, the Loathsome", "fusion")}
        for cid, (name, cat) in expect.items():
            self.assertEqual((self.by_id[cid]["name"], self.by_id[cid]["category"]), (name, cat), cid)
        self.assertEqual(self.by_id[184]["condition"], "If a Spell/Trap is Destroyed:")   # "Sell/Trap" typo
        self.assertEqual((self.by_id[186]["cost_kind"], self.by_id[186]["cost"]), ("arcane", 1))
        self.assertEqual((self.by_id[185]["cost_kind"], self.by_id[185]["cost"]), ("arcane", 3))   # 2026-11-17 costs
        self.assertEqual((self.by_id[187]["cost_kind"], self.by_id[187]["cost"]), ("ap", 2))
        self.assertIsNone(self.by_id[188]["cost"])
        # The 2026-11-10 export's old "Arcane" (Exhaust Spent) wording still reads as Spirit, at the 2026-11-03 costs.
        self.assertEqual((self.prev[185]["category"], self.prev[187]["category"]), ("spirit", "spirit"))
        self.assertEqual((self.prev[185]["cost"], self.prev[187]["cost"]), (4, 2))

    def test_light_and_dark_replace_heavenly_and_necrotic(self):
        types = {c["type"] for c in self.data["cards"]}
        self.assertNotIn("Heavenly", types)
        self.assertNotIn("Necrotic", types)
        self.assertEqual(self.by_id[13]["type"], "Dark")          # Chaos Witch is no longer typeless
        self.assertEqual(self.by_id[13]["art"]["type_icon"], "Card/types/dark.png")
        self.assertEqual(self.by_id[105]["type"], "Light")
        self.assertEqual(self.by_id[61]["condition"], "Unit with 20 or more ATK or DEF + Light Unit")

    def test_extra_deck_descriptions_leave_out_the_summon_requirement(self):
        for c in self.data["cards"]:
            if c["category"] in ("fusion", "arcane", "spirit") and c["condition"]:
                self.assertNotIn(c["condition"], c["description"], c["id"])

    def test_renamed_ids_follow_the_new_source_by_id(self):
        expect = {6: "Tag Team - L", 7: "Tag Team - B", 8: "Tag Team - S", 9: "Tag Team - F", 10: "Tag Team - W",
                  11: "Tag Team - J", 12: "Tag Team - X", 155: "Symbiote Spawn", 156: "Symbiote Larva",
                  157: "Symbiote Siphonophore"}
        for cid, name in expect.items():
            self.assertEqual(self.by_id[cid]["name"], name, cid)
        self.assertEqual(self.by_id[157]["name"], "Symbiote Siphonophore")
        for cid, name in {68: "Zeph, Monk of Ancient Wisdom", 73: "Man's Best Friend", 49: "Trap Hole of Ensnarement", 166: "Saboteurs' Guild",
                          179: "Tyrant's Lantern", 96: "Roma, Exile of The Order"}.items():
            self.assertEqual(self.by_id[cid]["name"], name, cid)
        names = [c["name"] for c in self.data["cards"] if c["category"] != "basic_unit"]
        self.assertEqual(len(names), len(set(names)), "a rename created a duplicate display name")

    def test_typed_special_values(self):
        self.assertEqual((self.by_id[95]["cost_kind"], self.by_id[95]["cost"]), ("arcane", 2))   # Mimic 2R
        self.assertEqual((self.by_id[183]["cost"], self.by_id[183]["atk"], self.by_id[183]["def"]), (3, 8, 0))
        self.assertEqual((self.by_id[183]["cost_kind"], self.prev[183]["cost_kind"]), ("spirit", "arcane"))   # 3S, was 3R
        self.assertEqual((self.by_id[175]["atk"], self.by_id[174]["atk"], self.by_id[174]["def"]), (34, 8, 20))   # Boom 2026-11-17
        self.assertEqual(self.prev[175]["atk"], 20)
        self.assertIsNone(self.by_id[176]["def"])          # Tritu ?/? since 2026-10-18
        self.assertEqual((self.by_id[65]["atk"], self.by_id[65]["def"]), (36, 12))
        self.assertIsNone(self.by_id[151]["atk"])          # Ultimate Dragon ?/? since 2026-11-03
        self.assertIsNone(self.by_id[96]["cost"])          # Roma ?R
        self.assertIsNone(self.by_id[95]["atk"])           # Mimic ?/?
        self.assertEqual(self.by_id[177]["type"], "")      # The Illusionist: typeless
        self.assertEqual((self.by_id[177]["atk"], self.by_id[177]["cost"]), (16, 3))   # 2026-11-17
        self.assertEqual((self.prev[177]["atk"], self.prev[177]["cost"]), (30, 5))
        self.assertEqual(self.by_id[177]["art"]["type_icon"], "Card/types/unknown.png")
        self.assertEqual((self.by_id[9]["cost"], self.by_id[9]["def"]), (2, 18))

    def test_confirmed_corrections_survive(self):
        self.assertEqual(self.by_id[48]["on_summon"], "Your opponent's Units Permanently lose -10 ATK.")   # the sheet's own, 2026-11-10
        self.assertNotIn("highest", self.by_id[48]["description"])
        for cid in (45, 47):
            self.assertEqual(self.by_id[cid]["condition"], "If your opponent's Unit in this Column declares an Attack:")
        self.assertEqual(self.by_id[1]["name"].find("("), -1)
        for cid in list(range(170, 178)) + [185, 187]:
            self.assertEqual(self.prev[cid]["condition"], "Exhaust Units from Spent whose combined Cost equals this Unit's Cost.")
        # 2026-11-17: the remaining Spirits add the leave-the-Field sentence; Tyde, Boom, Drako (Arcane),
        # Tritu and Fence (Units) have no summon requirement any more.
        for cid in (170, 171, 173, 174, 177):
            self.assertEqual(self.by_id[cid]["condition"], SPIRIT_CONDITION_11_17, cid)
        for cid in (172, 175, 176, 185, 187):
            self.assertEqual(self.by_id[cid]["condition"], "", cid)
        old = build_sheet(FIRST_18)
        self.assertEqual(old[170]["condition"], ic.SPIRIT_REQUIREMENT)   # the ambiguous wording is still replaced
        # Obsolete overrides dropped: the export now carries the confirmed wording.
        self.assertEqual(self.by_id[169]["on_field"], "At the start of your turn: draw a card.")
        self.assertNotIn("raw", self.by_id[169]["source"])
        self.assertEqual(self.by_id[90]["on_field"], "Once per turn: you can apply 1 Paralyse to a Unit.")
        self.assertEqual(self.by_id[183]["on_field"], "Once per turn: you can apply 4 Poison to a Unit in this Column.")

    def test_mirror_force_keeps_counting_cards_in_the_new_sentence_shape(self):
        # The 2026-10-20 and 2026-11-03 exports said "4 or more Units"; the owner confirmed cards (2026-11-03),
        # and the 2026-11-10 sheet says it itself.
        self.assertEqual(self.by_id[46]["condition"], "If your opponent Controls 4 or more cards and declares an Attack:")
        self.assertNotIn("raw", self.by_id[46]["source"])

    def test_rules_texts_and_their_sections_start_with_a_capital(self):
        self.assertEqual(ic.sentence_case("change the Stance."), "Change the Stance.")
        self.assertEqual(ic.sentence_case("On Destroy: change it. Once per turn: you can"), "On Destroy: Change it. Once per turn: you can")
        self.assertTrue(self.by_id[104]["on_summon"].startswith("Change the Stance"))
        self.assertIn("On Destroy: You must change the Stance of all Units.", self.by_id[147]["description"])

    def test_standardised_export_needs_no_typo_corrections(self):
        for cid in (40, 102, 141, 184, 186, 187):
            self.assertNotIn("raw", self.by_id[cid]["source"], cid)
        self.assertIn("Unit's", self.by_id[102]["on_field"])
        self.assertEqual(sorted(ic.TEXT_CORRECTIONS), [21, 135, 146, 160, 170, 179, 193, 194, 195, 197])
        self.assertTrue(self.by_id[147]["on_field"].endswith("Your opponent's Units cannot attack other Units if they can attack this Unit."))

    def test_l15_sneaky_snunday_reads_atk_def_only(self):
        text = "Until the end of this turn: all new and ongoing ATK/DEF gains and losses are reversed."
        self.assertEqual(self.by_id[154]["on_summon"], text)
        self.assertEqual(self.by_id[154]["description"], text)
        self.assertNotIn("raw", self.by_id[154]["source"])      # the 2026-11-10 sheet says it itself

    # ---- 2026-11-03 (JB Edit export): new layout and owner rulings

    def test_lowercase_sentence_starts_are_capitalised_and_kept_as_provenance(self):
        self.assertEqual(self.by_id[37]["on_summon"], "Apply 2 Pierce to this Unit.")
        self.assertEqual(self.by_id[37]["source"]["raw"]["On Summon/Play"], "apply 2 Pierce to this Unit.")
        self.assertEqual(self.by_id[181]["on_destruction"], "Take -10 HP Damage.")
        for c in self.data["cards"]:
            for k in ("condition", "on_summon", "on_field", "on_destruction"):
                self.assertFalse(c[k][:1].islower(), (c["id"], k))
                self.assertEqual(c[k], c[k].strip(), (c["id"], k))

    def test_owner_typo_fixes_of_2026_11_03(self):
        self.assertIn("If your opponent Summons a Unit, then that Unit Permanently loses -10 ATK.", self.by_id[21]["on_field"])
        self.assertTrue(self.by_id[146]["on_field"].startswith("Once per turn: you can Summon a Basic Unit"))
        self.assertIn("Dragon Unit: this Unit cannot be in Attack Stance", self.by_id[135]["on_field"])
        self.assertEqual(self.by_id[170]["on_summon"], "If your opponent Controls the same or more Units: you can discard a card to gain +1 AP.")   # 2026-11-17 rule

    def test_new_cards_of_2026_11_03(self):
        expect = {189: ("Owlbear Druid", "fusion", "Mage", "Physical", 34, 24, "Beast Unit + Physical Unit"),
                  190: ("Snow Tiger Paladin", "fusion", "Warrior", "Light", 18, 40, "Beast Unit + Light Unit")}
        for cid, (name, cat, race, ty, atk, df, mat) in expect.items():
            c = self.by_id[cid]
            self.assertEqual((c["name"], c["category"], c["race"], c["type"], c["atk"], c["def"], c["material"]),
                             (name, cat, race, ty, atk, df, mat), cid)
            # The 2026-11-10 export still had the "inspired" working names (kept as provenance);
            # the 2026-11-17 sheet carries the agreed names itself.
            self.assertEqual(self.prev[cid]["name"], name, cid)
            self.assertEqual(self.prev[cid]["source"]["raw"]["name"], name + " inspired")
            self.assertNotIn("name", c["source"].get("raw", {}), cid)
        box = self.by_id[191]
        self.assertEqual((box["name"], box["category"], box["cost_kind"], box["cost"]), ("Do Not Open Box", "trap", "ap", 2))
        self.assertEqual(box["condition"], "If your opponent Destroys this Trap:")
        self.assertEqual(box["on_summon"], "Summon a Unit from Draw or Spent in this Column.")   # 2026-11-17
        self.assertEqual(self.prev[191]["on_summon"], "Summon a Unit from Draw in this Column.")
        for cid in (189, 190, 191):
            self.assertIsNone(self.by_id[cid]["source"]["index"], cid)
            self.assertEqual(self.by_id[cid]["art"], {"image": "", "card_img": "", "type_icon": ""}, cid)
        # No index: sorted last, in id order (189-197 from earlier sheets, 198-203 new on 2026-11-17).
        self.assertEqual([c["id"] for c in self.data["cards"][-15:]], list(range(189, 204)))

    def test_legacy_mechanic_words_are_reworded_and_card_names_are_not(self):
        # 2026-11-17 (owner): Ritual -> Arcane, Arcane -> Spirit, Evolve -> Transform. The pinned sheet
        # still uses the old words; the texts read the new ones and the raw cell keeps the old.
        self.assertEqual(ic.legacy_wording("a Ritual Unit, an Arcane Unit, an evolved form, Evolution"),
                         "an Arcane Unit, a Spirit Unit, a transformed form, Transformation")
        self.assertEqual(ic.legacy_wording("Tribute for Ritual Sanct or a Ritual", {"Ritual Sanct"}),
                         "Tribute for Ritual Sanct or an Arcane")
        # The 2026-11-10 export (old words): Da Mage's text is reworded, the raw cell keeps the old word,
        # and the card name "Ritual Sanct" is left alone.
        self.assertIn("Fusion or Arcane Unit Summoned", self.prev[15]["on_field"])
        self.assertIn("Fusion or Ritual Unit Summoned", self.prev[15]["source"]["raw"]["On Field"])
        self.assertEqual(self.prev[91]["name"], "Ritual Sanct")
        # The 2026-11-17 sheet renamed the card itself and no longer says "Fusion or Ritual" for Da Mage.
        self.assertEqual(self.by_id[91]["name"], "Sanct of the Arcane")
        self.assertIn("apply 1 Pierce to the Unit Summoned", self.by_id[15]["on_field"])
        for c in self.data["cards"]:
            for key in ("condition", "on_summon", "on_field", "on_destruction", "material", "transform", "description"):
                self.assertNotRegex(c[key], r"(?i)ritual|evol", (c["id"], key))

    def test_transform_chains_of_2026_11_10(self):
        # L23 chains, with the Transform text the 2026-11-10 sheet states in `condition` (the old sheet's
        # "Evolution: ...", kept in source.raw). Every other card carries the empty fields; the Transform text
        # never joins the rules texts or the description. Built from that export, which must keep working.
        start = "At the start of your turn: you can Transform this Unit."
        burn = "If this Unit has Burn applied and ATK is more than Base: you can Transform this Unit."
        expect = {155: (start, 156), 156: (start, 157), 16: (burn, 14), 37: (burn, 181)}
        for cid, pair in expect.items():
            self.assertEqual((self.prev[cid]["transform"], self.prev[cid]["transforms_into"]), pair, cid)
            self.assertEqual(self.prev[cid]["condition"], "", cid)
            self.assertTrue(self.prev[cid]["source"]["raw"]["condition"].startswith("Evolution:"), cid)
        self.assertEqual(self.prev[160]["transforms_into"], 197)
        self.assertTrue(self.prev[160]["source"]["raw"]["condition"].startswith("Evolution:"))
        # The 2026-11-17 chain Sweeper -> Lone Warrior is declared in code and both cards exist in this export,
        # whose sheet states no condition for it: the default Transform text.
        self.assertEqual((self.prev[29]["transform"], self.prev[29]["transforms_into"]), (ic.TRANSFORM_TEXT, 38))
        for c in self.prev.values():
            if c["id"] not in expect and c["id"] not in (160, 29):
                self.assertEqual((c["transform"], c["transforms_into"]), ("", None), c["id"])
            self.assertNotIn("Transform", c["description"], c["id"])

    def test_transform_chains_of_2026_11_17(self):
        # The sheet's "Eternal" reads Shield in every text (STATUS_RENAMES); the raw cell keeps the old word.
        # The owner's chains of 17 Nov (Battle Komodo 35 -> 199 -> 200, Sweeper 29 -> 38, the Souls 160 -> 197
        # and 202 -> 203) beside the earlier ones; the sheet now says "Transformation: ..." (kept in source.raw).
        start = "At the start of your turn: you can Transform this Unit."
        burn = "If this Unit has Burn applied and ATK is more than Base: you can Transform this Unit."
        destroys = "If this Unit Destroys a Unit, you can Transform this Unit."
        expect = {155: (start, 156), 156: (start, 157), 16: (burn, 14), 37: (burn, 181),
                  29: ("If this Unit has had Shield applied, then you can Transform this Unit.", 38),
                  35: (destroys, 199), 199: (destroys, 200),
                  160: ("If you control Divine Serpent - Head, Body and Tail, then you can Transform this Unit. "
                        "Exhaust Divine Serpent - Head, Body and Tail.", 197),
                  202: ("If this Unit has 16 or more Burn applied: you can Transform this Unit.", 203)}
        spirits = (160, 202)          # the Souls: Spirit Units whose condition keeps the summon requirement
        for cid, pair in expect.items():
            c = self.by_id[cid]
            self.assertEqual((c["transform"], c["transforms_into"]), pair, cid)
            self.assertEqual(c["condition"], SPIRIT_CONDITION_11_17 if cid in spirits else "", cid)
            self.assertIn("Transformation:", c["source"]["raw"]["condition"], cid)
            self.assertNotIn("Evolution:", c["source"]["raw"]["condition"], cid)
        self.assertIn("had Eternal applied", self.by_id[29]["source"]["raw"]["condition"])
        for c in self.data["cards"]:
            self.assertIn("transform", c)
            self.assertIn("transforms_into", c)
            if c["id"] not in expect:
                self.assertEqual((c["transform"], c["transforms_into"]), ("", None), c["id"])
            self.assertNotIn("Transform", c["description"], c["id"])

    def test_an_older_export_builds_without_the_new_chains(self):
        old = build_sheet("RLDB Master - Card Database (2026-11-03).csv")
        self.assertEqual((old[37]["transform"], old[37]["transforms_into"]), ("", None))   # 181 was a Fusion then
        self.assertEqual(old[155]["transforms_into"], 156)

    # ---- 2026-11-10 (CD - JB edit)

    def test_new_cards_of_2026_11_10(self):
        expect = {192: ("Mithral Dome", "power", 1), 193: ("A Great Heist", "spell", 2),
                  194: ("Trap Hole of Suppression", "trap", 1), 195: ("Trap Hole of Spikes", "trap", 1),
                  196: ("Divine Serpent - Tail", "unit", 1), 197: ("The Great Leviathan", "unit", 4)}
        for cid, (name, cat, cost) in expect.items():
            c = self.prev[cid]
            self.assertEqual((c["name"], c["category"], c["cost"]), (name, cat, cost), cid)
        self.assertEqual((self.prev[197]["race"], self.prev[197]["type"]), ("God", ""))
        # 2026-11-17: The Great Leviathan costs 3 and is Water; the rest are unchanged.
        for cid, (name, cat, cost) in expect.items():
            c = self.by_id[cid]
            self.assertEqual((c["name"], c["category"], c["cost"]), (name, cat, 3 if cid == 197 else cost), cid)
        self.assertEqual((self.by_id[196]["atk"], self.by_id[196]["def"]), (8, 6))
        self.assertEqual((self.by_id[197]["race"], self.by_id[197]["type"], self.by_id[197]["atk"], self.by_id[197]["def"]), ("God", "Water", 40, 28))
        self.assertEqual(self.prev[196]["source"]["raw"]["id"], "")          # 2026-11-10: assigned, not in the sheet
        self.assertNotIn("raw", self.by_id[196]["source"])                    # 2026-11-17: the restored row carries its id
        self.assertEqual(self.by_id[194]["condition"], "If your opponent Summons a Unit in this card's Column:")
        self.assertEqual(self.by_id[197]["on_field"], "If your opponent Controls a Unit: this Unit can make a second attack.")

    def test_spell_text_moves_from_on_field_to_on_play(self):
        # The 2026-11-10 export put these Spells' text in On Field (moved, raw kept); the 2026-11-17 sheet
        # has it in On Summon/Play itself.
        for cid in (179, 193):
            self.assertEqual(self.prev[cid]["on_field"], "", cid)
            self.assertTrue(self.prev[cid]["on_summon"], cid)
            self.assertIn("On Field", self.prev[cid]["source"]["raw"], cid)
            self.assertEqual(self.by_id[cid]["on_field"], "", cid)
            self.assertEqual(self.by_id[cid]["on_summon"], self.prev[cid]["on_summon"], cid)
            self.assertNotIn("raw", self.by_id[cid]["source"], cid)
        self.assertEqual(self.by_id[179]["on_summon"], "Apply 1 Burn to a Unit, until the end of this turn: that Unit gains +4 ATK and is Fire Type.")

    def test_overwritten_materials_keep_their_previous_value(self):
        self.assertEqual(self.by_id[93]["material"], "Unit with 20 or more ATK or DEF + Physical Unit")
        self.assertEqual(self.by_id[189]["material"], "Beast Unit + Physical Unit")
        # The 2026-11-10 export overwrote Owlbear Druid's material cell (raw kept); the 2026-11-17 sheet has it right.
        self.assertEqual(self.prev[189]["material"], "Beast Unit + Physical Unit")
        self.assertEqual(self.prev[189]["source"]["raw"]["condition"], "Unit with 20 or more ATK or DEF + Physical Unit")
        self.assertNotIn("condition", self.by_id[189]["source"].get("raw", {}))

    def test_damage_conversion_costs_one_by_owner_ruling(self):
        self.assertEqual(self.by_id[47]["cost"], 1)
        self.assertNotIn("raw", self.by_id[47]["source"])         # the 2026-11-10 sheet says 1 itself

    def test_art_and_material_come_through_without_their_columns(self):
        prev = build_sheet("RLDB Master - Card Database (2026-10-20).csv")
        for cid, c in prev.items():
            self.assertEqual(self.by_id[cid]["art"], c["art"], cid)
        self.assertEqual(self.by_id[94]["material"], "2 Units with the same Type")
        self.assertEqual(self.by_id[146]["material"], "Basic Unit + Basic Unit + Basic Unit")
        self.assertEqual(self.by_id[170]["material"], self.by_id[170]["condition"])
        self.assertEqual(self.by_id[63]["material"], "")                    # Arcanes have none

    def test_empty_description_column_is_rebuilt_from_the_rules_texts(self):
        self.assertEqual(self.by_id[12]["description"],
                         "On Summon: If you Control another Unit in this Column: you can draw a card and gain +1 AP. "
                         "You can lose -1 AP to Summon a Unit with 20 ATK or less from Spent in this Column.")
        for c in self.data["cards"]:
            if c["category"] != "basic_unit":
                self.assertTrue(c["description"], c["id"])
            self.assertNotIn("description", c["source"].get("raw", {}), c["id"])

    def test_no_orphan_card_or_note(self):
        for c in self.data["cards"]:
            self.assertNotIn("If your HP is lower than your opponents, double this Units ATK", c["description"])


def made_up_card(cid, **kw):
    return dict({"id": cid, "name": "Card %d" % cid, "category": "unit", "race": "", "type": "Fire", "cost_kind": "ap",
                 "cost": 1, "atk": 10, "def": 10, "keywords": [], "condition": "", "on_summon": "", "on_field": "",
                 "start_turn": "", "once_per_turn": "", "ongoing": "", "on_destruction": "", "material": ""}, **kw)


class ReportTest(unittest.TestCase):
    """What --adopt tells the person about a new sheet, on made-up cards."""

    CARDS = [made_up_card(1), made_up_card(2)]

    def test_identical_data_reports_nothing(self):
        self.assertEqual(ic.report(self.CARDS, self.CARDS), [])

    def test_stat_change_is_listed_and_text_change_is_flagged(self):
        lines = ic.report(self.CARDS, [made_up_card(1), made_up_card(2, atk=30, ongoing="Something new.")])
        self.assertEqual(lines, ["stat  2 Card 2: atk 10 -> 30",
                                 "TEXT  2 Card 2: ongoing changed -- check whether the behaviour changed too"])

    def test_new_and_removed_ids_are_reported(self):
        self.assertEqual(ic.report(self.CARDS, self.CARDS + [made_up_card(3)]),
                         ["NEW card 3 Card 3: needs its behaviour scripted in card_scripts.gd"])
        self.assertEqual(ic.report(self.CARDS, self.CARDS[:1]), ["REMOVED IDs (not allowed): [2]"])

    def test_retired_ids_are_reported_but_not_refused(self):
        gone = min(ic.RETIRED_IDS)
        lines = ic.report(self.CARDS + [made_up_card(gone)], self.CARDS)
        self.assertEqual(len(lines), 1)
        self.assertTrue(lines[0].startswith("RETIRED"), lines)


class AdoptTest(unittest.TestCase):
    """--adopt, in a temporary folder that stands in for rules/sources and legion/data."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.src, self.out = os.path.join(tmp.name, "sources"), os.path.join(tmp.name, "data")
        os.mkdir(self.src)
        os.mkdir(self.out)
        active = os.path.join(self.src, "active-card-source.json")
        for name in (ic.CARD_SOURCE, "RLDB Master - Card Database (2026-10-20).csv"):      # the second has the art
            shutil.copyfile(os.path.join(ic.SRC, name), os.path.join(self.src, name))
        with open(active, "w", encoding="utf-8") as fh:
            json.dump({"file": ic.CARD_SOURCE, "sha256": ic.CARD_SOURCE_SHA256, "previous": ic.PREVIOUS_SOURCES}, fh)
        patch = mock.patch.multiple(ic, SRC=self.src, OUT=self.out, ACTIVE=active)
        patch.start()
        self.addCleanup(patch.stop)
        self.export = os.path.join(tmp.name, "export.csv")
        self.rows = ic.project_files.read_sheet(os.path.join(self.src, ic.CARD_SOURCE))

    def adopt(self, path):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = ic.adopt(path)
        return code, out.getvalue()

    def files(self):
        return {os.path.relpath(os.path.join(d, f), self.src) for d, _, fs in os.walk(self.src) for f in fs} \
            | {"data/" + f for f in os.listdir(self.out)}

    def test_adopting_the_active_source_does_nothing(self):
        before = self.files()
        self.assertEqual(self.adopt(os.path.join(self.src, ic.CARD_SOURCE))[0], 0)
        self.assertEqual(self.files(), before)

    def test_a_new_sheet_is_kept_pinned_and_imported(self):
        unit = next(r for r in self.rows if r["category"] == "Unit" and r["atk"].isdigit())
        unit["atk"] = str(int(unit["atk"]) + 2)
        write_sheet(self.export, self.rows)
        code, text = self.adopt(self.export)
        self.assertEqual(code, 0, text)
        self.assertIn("stat  %s " % unit["id"], text)
        pinned = ic._active()
        self.assertEqual(pinned["previous"][0], ic.CARD_SOURCE)
        self.assertEqual(ic.sha256(os.path.join(self.src, pinned["file"])), pinned["sha256"])
        cards = {c["id"]: c for c in ic.project_files.read_json(os.path.join(self.out, "cards.json"))["cards"]}
        self.assertEqual(cards[int(unit["id"])]["atk"], int(unit["atk"]))
        self.assertEqual(cards[int(unit["id"])]["source"]["file"], pinned["file"])

    def test_a_sheet_that_loses_a_card_or_cannot_be_read_changes_nothing(self):
        before = self.files()
        plain = next(i for i, r in enumerate(self.rows) if r["category"] == "Spell" and not r["T to"] and not r["T from"])
        write_sheet(self.export, self.rows[:plain] + self.rows[plain + 1:])
        code, text = self.adopt(self.export)
        self.assertEqual(code, 2)
        self.assertIn("REMOVED IDs", text)
        self.rows[plain]["category"] = "No such category"
        write_sheet(self.export, self.rows)
        self.assertEqual(self.adopt(self.export)[0], 2)
        self.assertEqual(self.files(), before)


class TributeCostTest(unittest.TestCase):
    """From the 2026-12-07 sheet on, Arcane / Spirit costs sit in Tribute Materials ("2 Arcane"; a bare "2" from
    2026-12-08); only the number is used."""

    def test_cost_number_comes_from_tribute_materials(self):
        by_id = build_sheet("RLDB Master - Card Database (2026-12-08).csv")
        self.assertEqual((by_id[62]["cost_kind"], by_id[62]["cost"], by_id[62]["material"]), ("arcane", 2, ""))
        self.assertEqual((by_id[96]["cost_kind"], by_id[96]["cost"]), ("arcane", None))       # "?"
        self.assertEqual((by_id[170]["cost_kind"], by_id[170]["cost"]), ("spirit", 1))
        self.assertEqual(by_id[170]["material"], ic.SPIRIT_REQUIREMENT)
        self.assertEqual(by_id[62]["source"]["raw"]["Tribute Materials"], "2")       # 2026-12-08: bare number

    def test_pattern(self):
        self.assertEqual(ic.TRIBUTE_COST.match("3 Spirit").group(1), "3")
        self.assertEqual(ic.TRIBUTE_COST.match("? Arcane").group(1), "?")
        self.assertIsNone(ic.TRIBUTE_COST.match("Mage Unit + Water Unit"))

    def test_bare_number_2026_12_08(self):
        """2026-12-08 sheet: the cell holds only the number ("2", "?" for Roma); the category says Arcane or Spirit."""
        self.assertEqual(ic.TRIBUTE_COST.match("2").group(1), "2")
        self.assertEqual(ic.TRIBUTE_COST.match("?").group(1), "?")
        self.assertIsNone(ic.TRIBUTE_COST.match("2 Basic Units"))
        self.assertIsNone(ic.TRIBUTE_COST.match("Unit with 20 or more ATK or DEF + Earth Unit"))


if __name__ == "__main__":
    unittest.main()
