extends GdUnitTestSuite
## M batch (owner feedback 9 Nov 2026).
## M6: every inspect entry point draws a card's rules as the same coloured timing sections, because
##     MatchView.summary_view (draft, rewards, deck builder, card list) carries the same text_parts
##     and abilities as MatchView.def_view (game log, draft list, transform preview).
## Owner, 24 Nov 2026: every card list follows the sheet's index (the full master gives every card one;
## the M8 kind-first grouping is gone). History: M8 ordered by kind first, so the 3 Nov cards with no sheet index
##     (Owlbear Druid, Snow Tiger Paladin: Fusions; Do Not Open Box: a Trap) sit with their kind. The
##     10 Nov cards have no sheet index either (Mithral Dome: a Power; A Great Heist: a Spell; Trap Hole
##     of Suppression / of Spikes: Traps; Divine Serpent - Tail: a Unit; The Great Leviathan: a Unit,
##     transformation-only, so not collectible). The 17 Nov cards have no sheet index either (Muscle of the
##     Marked Claw: a Unit; Angered / Bloodlust Komodo and Zadus: Units, transformation-only; Heretic of the
##     Divine Order and Soul of Burning Revenge: Spirits).

const OWLBEAR := 189
const SNOW_TIGER := 190
const BOX := 191
const MITHRAL_DOME := 192
const GREAT_HEIST := 193
const TH_SUPPRESSION := 194
const TH_SPIKES := 195
const SERPENT_TAIL := 196
const LEVIATHAN := 197
const MUSCLE := 198
const ANGERED_KOMODO := 199
const ENRAGED_KOMODO := 200
const HERETIC := 201
const BURNING_SOUL := 202
const ZADUS := 203


# ---------------------------------------------------------------- M6

func test_summary_view_and_def_view_give_identical_rule_sections_for_every_card() -> void:
	var n := 0
	for d in CardDB.all():
		var id := int(d["id"])
		var sv := MatchView.summary_view(Series.card_summary(id))
		var dv := MatchView.def_view(id)
		assert_array(sv.get("text_parts", [])).override_failure_message("text_parts differ for card %d" % id).is_equal(dv["text_parts"])
		assert_array(sv.get("abilities", [])).override_failure_message("abilities differ for card %d" % id).is_equal(dv.get("abilities", []))
		assert_str(String(sv["text"])).is_equal(String(dv["text"]))
		n += 1
	assert_int(n).is_equal(239)                           # 209 + the 23 cards of 2026-11-24 + 3 of 2026-12-03 + 15 of 2026-12-09 + 2 of 2026-12-10 - 13 deleted 2026-12-10 (b)


func test_spawn_and_larva_both_have_separate_sections() -> void:
	# The owner's example: Symbiote Spawn showed one "Rules" block, Larva (def_view) separate ones.
	var spawn := MatchView.summary_view(Series.card_summary(155))
	assert_int((spawn["text_parts"] as Array).size()).is_greater(1)
	assert_int((MatchView.def_view(156)["text_parts"] as Array).size()).is_greater(1)


# ---------------------------------------------------------------- M8

func _ids(defs: Array) -> Array:
	return defs.map(func(d): return int(d["id"]))


func _index(d: Dictionary) -> int:
	return int(d["source"]["index"])


func test_collectible_follows_the_sheet_index() -> void:
	var defs := CardDB.collectible()
	for i in range(1, defs.size()):
		assert_int(_index(defs[i])).is_greater(_index(defs[i - 1]))


func test_each_god_follows_its_soul_in_catalogue_order() -> void:
	var rank := CardDB.catalogue_rank()
	for pair in [[BURNING_SOUL, ZADUS], [204, HERETIC], [205, 22], [208, 161], [209, 21]]:
		assert_int(int(rank[pair[1]])).override_failure_message("%s" % [pair]).is_equal(int(rank[pair[0]]) + 1)
	# 2026-12-03 sheet: Leviathan follows Soul of Crashing Ocean (the Serpent parts moved up among the Units,
	# sheet index 86-88). 2026-12-07 sheet: Auric's Disciple moved up among the Warriors (index 64), still before Auric.
	assert_int(int(rank[LEVIATHAN])).is_equal(int(rank[160]) + 1)
	assert_bool(int(rank[SERPENT_TAIL]) < int(rank[160])).is_true()
	assert_int(int(rank[23])).is_equal(int(rank[206]) + 1)
	assert_bool(int(rank[207]) < int(rank[23])).is_true()


func test_within_a_kind_the_source_order_is_kept() -> void:
	var defs := CardDB.collectible()
	for i in range(1, defs.size()):
		var a: Dictionary = defs[i - 1]
		var b: Dictionary = defs[i]
		if a["category"] != b["category"]:
			continue
		assert_bool(CardDB._order_before(a, b)).is_true()


func test_all_keeps_plain_source_order_for_rules_code() -> void:
	var defs := CardDB.all()
	for i in range(1, defs.size()):
		assert_int(_index(defs[i])).is_greater(_index(defs[i - 1]))


func test_browser_catalogue_index_and_deck_list_follow_the_sheet_index() -> void:
	var idx := CardBrowser.catalogue_index()
	const ELEMENTAL_MASTERY := 88     # index 150 (a Power)
	const NOBLE_ARTHUR := 222         # index 192 (an Arcane)
	assert_int(int(idx[BOX])).is_less(int(idx[ELEMENTAL_MASTERY]))
	var deck := [NOBLE_ARTHUR, ELEMENTAL_MASTERY, BOX]
	assert_array(DeckBuilder.catalogue_sorted(deck, idx)).is_equal([BOX, ELEMENTAL_MASTERY, NOBLE_ARTHUR])
	assert_array(CardDB.sort_ids(deck)).is_equal([BOX, ELEMENTAL_MASTERY, NOBLE_ARTHUR])
	var extra := [NOBLE_ARTHUR, OWLBEAR, SNOW_TIGER]
	assert_array(DeckBuilder.catalogue_sorted(extra, idx)).is_equal([SNOW_TIGER, OWLBEAR, NOBLE_ARTHUR])


func test_sort_ids_keeps_duplicates_and_puts_unknown_ids_last() -> void:
	assert_array(CardDB.sort_ids([999999, BOX, 1, BOX])).is_equal([1, BOX, BOX, 999999])


func test_match_extra_deck_view_lists_in_catalogue_order() -> void:
	var deck := [222, OWLBEAR, 1, 1, 1, SNOW_TIGER]
	var m := MatchEngine.new()
	m.setup([deck, deck.duplicate()], 0, 7)
	var v := MatchView.build(m, 0)
	var shown: Array = v["players"][0]["extra"].map(func(c): return int(c["id"]))
	assert_array(shown).is_equal([SNOW_TIGER, OWLBEAR, 222])     # sheet indexes 176, 177, 192
