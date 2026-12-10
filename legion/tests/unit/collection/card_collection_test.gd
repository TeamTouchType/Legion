extends GdUnitTestSuite
## CardCollection (owner, 10 Dec 2026, design/card-collection.md): copies, buy/spin with GemBank (atomic), the spin odds
## (seeded), alt art only for Extra Deck cards, free Basic Units, mastery tiers and borders, corrupt/hostile files and
## the cloud merge rule.

const PATH := "user://test_card_collection_core.json"
const GEMS := "user://test_card_collection_core_gems.cfg"
const BASIC := 1      # Basic Mage (basic_unit)
const UNIT := 7       # Tag Team - B (unit)
const SPELL := 80     # Wings of Aurenthor
const FUSION := 59    # Abysslord the Tidecaller
const ARCANE := 222
const SPIRIT := 171


func before_test() -> void:
	CardCollection.PATH = PATH
	PlayerProfile.path_override = GEMS
	_wipe()


func after_test() -> void:
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	for p in [PATH, GEMS, PATH + ".corrupt", PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	CardCollection.reset_cache()


func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r


# ------------------------------------------------------------------------------------------------------------- data

func test_odds_and_prices_come_from_data() -> void:
	var o := CardCollection.odds()
	assert_float(o["common"]).is_equal_approx(0.5, 0.0001)
	assert_float(o["foil"]).is_equal_approx(0.3, 0.0001)
	assert_float(o["gilded"]).is_equal_approx(0.15, 0.0001)
	assert_float(o["holo"]).is_equal_approx(0.05, 0.0001)
	assert_float(o["alt"]).is_equal_approx(0.1, 0.0001)
	assert_dict(CardCollection.prices()).is_equal({"spin": 800, "buy": 150})


func test_six_tiers_with_low_thresholds() -> void:
	var t := CardCollection.tiers()
	assert_int(t.size()).is_equal(6)
	assert_array(t.map(func(d): return d["reward"])).is_equal(
		["border_bronze", "icon", "border_silver", "border_gold", "summon_anim", "border_elemental"])
	for d in t:
		assert_int(int(d["plays"])).is_less_equal(20)
		assert_int(int(d["wins"])).is_less_equal(5)


# ----------------------------------------------------------------------------------------------------------- copies

func test_a_new_player_owns_nothing_but_basics_are_free() -> void:
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_int(CardCollection.deck_limit(UNIT)).is_equal(0)
	assert_bool(CardCollection.is_free(BASIC)).is_true()
	assert_bool(CardCollection.is_free(UNIT)).is_false()
	assert_bool(CardCollection.is_free(FUSION)).is_false()
	assert_int(CardCollection.deck_limit(BASIC)).is_greater_equal(99)
	assert_bool(CardCollection.has_saved()).is_false()


func test_grant_adds_a_copy_with_a_unique_uid_and_survives_reload() -> void:
	var rev := CardCollection.revision
	var a := CardCollection.grant(UNIT)
	var b := CardCollection.grant(UNIT, "holo")
	assert_str(a["uid"]).is_not_empty()
	assert_str(a["uid"]).is_not_equal(b["uid"])
	assert_str(a["src"]).is_equal("grant")
	assert_int(CardCollection.revision).is_equal(rev + 2)
	CardCollection.reset_cache()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(2)
	assert_int(CardCollection.deck_limit(UNIT)).is_equal(2)
	assert_array(CardCollection.variants(UNIT).map(func(v): return [v["key"], v["count"]])).is_equal(
		[["common", 1], ["holo", 1]])


func test_alt_art_grant_only_sticks_on_extra_deck_cards() -> void:
	var u := CardCollection.grant(UNIT, "gilded", "alt", "super")
	assert_str(u["art"]).is_equal("original")
	assert_str(u["alt_rarity"]).is_equal("")
	var f := CardCollection.grant(FUSION, "gilded", "alt", "")
	assert_str(f["art"]).is_equal("alt")
	assert_str(f["alt_rarity"]).is_equal("super")   # follows the finish when not given
	assert_str(CardCollection.variants(FUSION)[0]["key"]).is_equal("alt_super")


func test_changed_event_fires_on_save() -> void:
	var hits := [0]
	var cb := func(): hits[0] += 1
	CardCollection.events().changed.connect(cb)
	CardCollection.grant(UNIT)
	CardCollection.events().changed.disconnect(cb)
	assert_int(hits[0]).is_equal(1)


func test_variant_keys_round_trip() -> void:
	assert_str(CardCollection.variant_key("holo", "original", "")).is_equal("holo")
	assert_str(CardCollection.variant_key("foil", "alt", "rare")).is_equal("alt_rare")
	assert_dict(CardCollection.variant_parts("alt_ultra")).is_equal({"finish": "holo", "art": "alt", "alt_rarity": "ultra"})
	assert_dict(CardCollection.variant_parts("gilded")).is_equal({"finish": "gilded", "art": "original", "alt_rarity": ""})
	assert_dict(CardCollection.variant_parts("bogus")).is_equal({"finish": "common", "art": "original", "alt_rarity": ""})


func test_resolve_variants_keeps_owned_choices_and_fills_the_rest() -> void:
	CardCollection.grant(UNIT, "holo")
	CardCollection.grant(UNIT, "foil")
	CardCollection.grant(UNIT)
	# Asked for two holos but only one is owned: the second takes another owned variant.
	assert_array(CardCollection.resolve_variants(UNIT, 3, ["holo", "holo"])).is_equal(["holo", "common", "foil"])
	# Free cards fall back to Common.
	assert_array(CardCollection.resolve_variants(BASIC, 2, ["holo"])).is_equal(["common", "common"])


# --------------------------------------------------------------------------------------------------------- purchase

func test_buy_spends_150_and_adds_a_common_copy() -> void:
	GemBank.add(200)
	var c := CardCollection.buy_copy(UNIT)
	assert_str(c["finish"]).is_equal("common")
	assert_str(c["art"]).is_equal("original")
	assert_str(c["src"]).is_equal("buy")
	assert_int(GemBank.total()).is_equal(50)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)


func test_buy_without_enough_gems_charges_nothing_and_grants_nothing() -> void:
	GemBank.add(149)
	assert_dict(CardCollection.buy_copy(UNIT)).is_empty()
	assert_int(GemBank.total()).is_equal(149)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_str(CardCollection.buy_block_reason(UNIT)).is_not_empty()


func test_basics_cannot_be_bought_but_can_be_spun() -> void:
	GemBank.add(1000)
	assert_dict(CardCollection.buy_copy(BASIC)).is_empty()
	assert_int(GemBank.total()).is_equal(1000)
	var c := CardCollection.spin(BASIC, _rng(3))
	assert_bool(c.is_empty()).is_false()
	assert_int(GemBank.total()).is_equal(200)


func test_spin_spends_800_and_matches_roll() -> void:
	GemBank.add(800)
	var expect := CardCollection.roll(FUSION, _rng(42))
	var c := CardCollection.spin(FUSION, _rng(42))
	assert_str(c["finish"]).is_equal(expect["finish"])
	assert_str(c["art"]).is_equal(expect["art"])
	assert_str(c["src"]).is_equal("spin")
	assert_int(GemBank.total()).is_equal(0)
	assert_int(CardCollection.owned_count(FUSION)).is_equal(1)


func test_spin_without_enough_gems_is_atomic() -> void:
	GemBank.add(799)
	assert_dict(CardCollection.spin(UNIT, _rng(1))).is_empty()
	assert_int(GemBank.total()).is_equal(799)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)


func test_unwritable_collection_charges_nothing() -> void:
	GemBank.add(800)
	CardCollection.PATH = "user://no_such_dir_cc/x/collection.json"
	CardCollection.reset_cache()
	assert_dict(CardCollection.buy_copy(UNIT)).is_empty()
	assert_dict(CardCollection.spin(UNIT, _rng(1))).is_empty()
	assert_int(GemBank.total()).is_equal(800)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)


func test_unknown_or_uncollectible_cards_cannot_be_bought() -> void:
	GemBank.add(5000)
	assert_dict(CardCollection.buy_copy(99999)).is_empty()
	assert_dict(CardCollection.spin(99999, _rng(1))).is_empty()
	assert_int(GemBank.total()).is_equal(5000)


# ------------------------------------------------------------------------------------------------------------- odds

func test_roll_is_deterministic_for_a_seed() -> void:
	for s in [1, 7, 99]:
		assert_dict(CardCollection.roll(FUSION, _rng(s))).is_equal(CardCollection.roll(FUSION, _rng(s)))


func test_roll_distribution_follows_the_odds() -> void:
	var rng := _rng(20261210)
	var n := 20000
	var counts := {"common": 0, "foil": 0, "gilded": 0, "holo": 0}
	var alt := 0
	for i in n:
		var r := CardCollection.roll(SPIRIT, rng)
		counts[r["finish"]] += 1
		if r["art"] == "alt":
			alt += 1
			var want: String = CardCollection.alt_rarity_of(r["finish"])
			assert_str(r["alt_rarity"]).is_equal(want)
	assert_float(counts["common"] / float(n)).is_equal_approx(0.5, 0.02)
	assert_float(counts["foil"] / float(n)).is_equal_approx(0.3, 0.02)
	assert_float(counts["gilded"] / float(n)).is_equal_approx(0.15, 0.015)
	assert_float(counts["holo"] / float(n)).is_equal_approx(0.05, 0.01)
	assert_float(alt / float(n)).is_equal_approx(0.1, 0.015)


func test_alt_art_only_for_extra_deck_cards() -> void:
	for id in [UNIT, SPELL, BASIC]:
		var rng := _rng(5)
		for i in 2000:
			assert_str(CardCollection.roll(id, rng)["art"]).is_equal("original")
	for id in [FUSION, ARCANE, SPIRIT]:
		var rng := _rng(5)
		var any := false
		for i in 500:
			any = any or CardCollection.roll(id, rng)["art"] == "alt"
		assert_bool(any).is_true()


func test_alt_rarity_mapping() -> void:
	assert_str(CardCollection.alt_rarity_of("common")).is_equal("rare")
	assert_str(CardCollection.alt_rarity_of("foil")).is_equal("rare")
	assert_str(CardCollection.alt_rarity_of("gilded")).is_equal("super")
	assert_str(CardCollection.alt_rarity_of("holo")).is_equal("ultra")


# ---------------------------------------------------------------------------------------------------------- mastery

func test_mastery_tiers_follow_plays_and_wins() -> void:
	assert_int(CardCollection.tier(UNIT)).is_equal(0)
	CardCollection.record_play(UNIT)
	assert_int(CardCollection.tier(UNIT)).is_equal(1)
	CardCollection.record_plays({UNIT: 4})
	assert_int(CardCollection.tier(UNIT)).is_equal(2)   # 5 plays but tier 3 needs a win
	var m := CardCollection.mastery(UNIT)
	assert_int(m["plays"]).is_equal(5)
	assert_int(m["next"]["tier"]).is_equal(3)
	assert_str(m["next"]["reward"]).is_equal("border_silver")
	assert_array(m["next"]["needs"]).is_equal([
		{"what": "plays", "label": "Play this card", "have": 5, "need": 5},
		{"what": "wins", "label": "Win with this card in your deck", "have": 0, "need": 1}])
	CardCollection.record_win([UNIT, UNIT, SPELL])
	assert_int(CardCollection.tier(UNIT)).is_equal(3)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)   # once per distinct id
	assert_int(CardCollection.mastery(SPELL)["wins"]).is_equal(1)
	assert_int(CardCollection.tier(SPELL)).is_equal(0)              # a win without a play reaches nothing


func test_mastery_tops_out_at_six() -> void:
	CardCollection.record_plays({FUSION: 20})
	for i in 5:
		CardCollection.record_win([FUSION])
	var m := CardCollection.mastery(FUSION)
	assert_int(m["tier"]).is_equal(6)
	assert_dict(m["next"]).is_empty()
	assert_array(CardCollection.unlocked_borders(FUSION)).is_equal(CardCollection.BORDERS)


func test_record_win_key_counts_once() -> void:
	assert_bool(CardCollection.record_win([UNIT], "g1")).is_true()
	assert_bool(CardCollection.record_win([UNIT], "g1")).is_false()
	CardCollection.reset_cache()
	assert_bool(CardCollection.record_win([UNIT], "g1")).is_false()
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)


func test_borders_unlock_and_choose() -> void:
	assert_array(CardCollection.unlocked_borders(UNIT)).is_equal(["standard"])
	assert_bool(CardCollection.set_border(UNIT, "bronze")).is_false()
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")
	CardCollection.record_play(UNIT)
	assert_array(CardCollection.unlocked_borders(UNIT)).is_equal(["standard", "bronze"])
	assert_bool(CardCollection.icon_unlocked(UNIT)).is_false()
	assert_bool(CardCollection.set_border(UNIT, "bronze")).is_true()
	assert_bool(CardCollection.set_border(UNIT, "nonsense")).is_false()
	CardCollection.reset_cache()
	assert_str(CardCollection.border_of(UNIT)).is_equal("bronze")
	CardCollection.record_plays({UNIT: 2})
	assert_bool(CardCollection.icon_unlocked(UNIT)).is_true()
	assert_array(CardCollection.unlocked_icon_ids()).contains([UNIT])


func test_a_chosen_border_no_longer_unlocked_reads_standard() -> void:
	_write(JSON.stringify({"borders": {str(UNIT): {"b": "gold", "t": 5}}}))
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")


# ---------------------------------------------------------------------------------------------- corrupt / hostile

func test_corrupt_files_read_as_empty() -> void:
	for text in ["", "{", "null", "[1,2,3]", "\"x\"", "{\"copies\": 5, \"mastery\": [], \"borders\": \"x\"}"]:
		_write(text)
		assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
		assert_int(CardCollection.tier(UNIT)).is_equal(0)
		assert_str(CardCollection.border_of(UNIT)).is_equal("standard")


func test_hostile_entries_are_dropped_or_clamped() -> void:
	var copies := [
		{"uid": "a", "id": UNIT, "finish": "holo"},
		{"uid": "a", "id": UNIT, "finish": "foil"},            # duplicate uid
		{"uid": "", "id": UNIT},                                # no uid
		{"uid": "b", "id": "7"},                                # id not a number
		{"uid": "c", "id": -3},
		{"uid": "d", "id": UNIT, "finish": "rainbow", "art": "alt", "src": "hack"},
		{"uid": "x".repeat(500), "id": UNIT},
		"junk", 5, null,
	]
	_write(JSON.stringify({"copies": copies, "mastery": {str(UNIT): {"plays": 1e15, "wins": -4}, "zz": {"plays": 3}},
		"borders": {str(UNIT): {"b": "<script>"}}, "won": [1, "k"]}))
	var cs := CardCollection.copies_of(UNIT)
	assert_int(cs.size()).is_equal(2)
	assert_str(cs[0]["finish"]).is_equal("holo")
	assert_str(cs[1]["finish"]).is_equal("common")
	assert_str(cs[1]["art"]).is_equal("original")     # alt art is for Extra Deck cards only
	assert_str(cs[1]["src"]).is_equal("grant")
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(CardCollection.MAX_COUNTER)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)


func test_a_corrupt_file_is_set_aside_before_it_is_overwritten() -> void:
	_write("{\"copies\": [{\"uid\": \"keep\", \"id\": 7}")    # cut short
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	CardCollection.grant(UNIT)
	assert_bool(FileAccess.file_exists(PATH + ".corrupt")).is_true()
	assert_str(FileAccess.get_file_as_string(PATH + ".corrupt")).contains("keep")
	CardCollection.reset_cache()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	assert_bool(FileAccess.file_exists(PATH + ".tmp")).is_false()


func test_an_oversized_file_reads_as_empty() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{\"copies\": [{\"uid\":\"q\",\"id\":7}]}" + " ".repeat(CardCollection.MAX_FILE_BYTES))
	f.close()
	CardCollection.reset_cache()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)


# ------------------------------------------------------------------------------------------------------------ cloud

func test_merge_unions_copies_takes_max_counters_and_newest_border() -> void:
	CardCollection.grant(UNIT, "foil")
	CardCollection.record_plays({UNIT: 10})
	CardCollection.record_win([UNIT])
	CardCollection.record_win([UNIT])
	CardCollection.set_border(UNIT, "silver")
	var local_uid: String = CardCollection.copies_of(UNIT)[0]["uid"]
	var bt := int(CardCollection.snapshot()["borders"][str(UNIT)]["t"])
	var remote := {"copies": [{"uid": local_uid, "id": UNIT, "finish": "foil"}, {"uid": "remote1", "id": FUSION, "finish": "holo"}],
		"mastery": {str(UNIT): {"plays": 3, "wins": 4}, str(SPELL): {"plays": 2, "wins": 0}},
		"borders": {str(UNIT): {"b": "bronze", "t": bt + 1000}}, "won": ["r1"]}
	assert_bool(CardCollection.merge(remote)).is_true()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	assert_int(CardCollection.owned_count(FUSION)).is_equal(1)
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(10)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(4)
	assert_int(CardCollection.mastery(SPELL)["plays"]).is_equal(2)
	assert_str(CardCollection.border_of(UNIT)).is_equal("bronze")
	# The same remote again changes nothing.
	assert_bool(CardCollection.merge(remote)).is_false()
	# An older border choice loses.
	remote["borders"] = {str(UNIT): {"b": "standard", "t": 1}}
	CardCollection.merge(remote)
	assert_str(CardCollection.border_of(UNIT)).is_equal("bronze")


func test_merge_never_loses_a_local_purchase() -> void:
	GemBank.add(150)
	var c := CardCollection.buy_copy(UNIT)
	CardCollection.merge({"copies": []})
	CardCollection.merge("garbage")
	assert_array(CardCollection.copies_of(UNIT).map(func(x): return x["uid"])).is_equal([c["uid"]])


# ------------------------------------------------------------------------------------------------------------ views

func test_view_keys_leave_defaults_out() -> void:
	assert_dict(CardCollection.view_keys("common", "original", "", "standard")).is_empty()
	assert_dict(CardCollection.view_keys("holo", "alt", "ultra", "gold")).is_equal(
		{"finish": "holo", "alt_art": true, "alt_rarity": "ultra", "border": "gold"})
	assert_dict(CardCollection.view_keys("evil", "alt", "evil", "evil")).is_empty()


func test_deck_looks_follow_variants_and_borders() -> void:
	CardCollection.grant(UNIT, "holo")
	CardCollection.grant(UNIT)
	CardCollection.record_play(UNIT)
	CardCollection.set_border(UNIT, "bronze")
	var deck := {"cards": [UNIT, BASIC, UNIT], "variants": {str(UNIT): ["common", "holo"]}}
	var looks := CardCollection.deck_looks(deck)
	assert_dict(looks).is_equal({str(UNIT): {"v": ["common", "holo"], "b": "bronze"}})
	assert_dict(CardCollection.look_of(looks, UNIT, 0)).is_equal({"border": "bronze"})
	assert_dict(CardCollection.look_of(looks, UNIT, 1)).is_equal({"finish": "holo", "border": "bronze"})
	assert_dict(CardCollection.look_of(looks, UNIT, 2)).is_equal({"border": "bronze"})
	assert_dict(CardCollection.look_of(looks, BASIC, 0)).is_empty()


func test_clean_looks_rejects_hostile_maps() -> void:
	var raw := {str(UNIT): {"v": ["holo", "evil", 5, "alt_ultra"], "b": "platinum"}, "abc": {"v": ["holo"]},
		"999999": {"v": ["holo"]}, str(FUSION): {"v": ["alt_ultra"], "b": "gold"}, str(SPELL): {"v": ["common"]}}
	var c := CardCollection.clean_looks(raw)
	assert_dict(c).is_equal({str(UNIT): {"v": ["holo", "common", "common", "holo"], "b": "standard"},
		str(FUSION): {"v": ["alt_ultra"], "b": "gold"}})
	assert_dict(CardCollection.look_of(c, FUSION, 0)).is_equal(
		{"finish": "holo", "alt_art": true, "alt_rarity": "ultra", "border": "gold"})
	assert_dict(CardCollection.clean_looks("x")).is_empty()
	var big := {}
	for i in 500:
		big[str(i + 1)] = {"v": ["holo"]}
	assert_int(CardCollection.clean_looks(big).size()).is_less_equal(CardCollection.MAX_LOOK_IDS)
