extends GdUnitTestSuite
## The owner's upgrade CSV of 11 Dec 2026 (design/data/upgrades-2026-12-11.csv, ledger #31): data/card_upgrades.json
## holds its 13 upgrades in its order with its names, Effect text (verbatim), icon and colour words; and its
## restrictions decide who may receive which upgrade wherever upgrades are offered: Innate never on an Extra Deck card,
## Economy never on a Trap, the "this Unit" upgrades on Units only, Gold Stash and Replay only in the campaign (Replay
## only on a card with an effect that can be activated). The Series reward roll, the rest site (a campaign room), the
## Series view's `upgradable` flag, the rewards UI (CardStamps) and the bot's options all agree.

## The CSV's rows: key, Name, Effect, Colour, Icon.
const CSV := [
	["innate", "Innate", "This card is placed on top of your deck when the duel starts.", "Gold", "Support seal"],
	["economy", "Economy", "First time this card is played, gain +1 AP.", "Amber", "Gem Seal"],
	["vitality", "Vitality", "First time this card is played, you Heal +10 HP.", "Red", "Heart seal"],
	["empower", "Empower", "First time this card is played, your Unit's on the Field permanently gain +4 ATK.", "Green", "Sword seal"],
	["tag_team", "Tag Team", "First time this card is played, add a card in it's category from Draw to Hand", "Blue", "Friendship seal"],
	["supplies", "Supplies", "First time this card is played, draw 2 cards and discard 1 card.", "Brown", "Cargo seal"],
	["elemental", "Elemental", "First time this Unit is used for a Fusion, it counts as any Type.", "Rainbow", "Rainbow seal"],
	["cursed_idol", "Cursed Idol", "First time this Unit is Tributed, you can apply 6 Poison to a Unit.", "Purple", "Dark seal"],
	["dead_mans_switch", "Dead Mans Switch", "First time this Unit is Destroyed, Destroy the Attacking Unit.", "Explosion colours", "Explosive seal"],
	["magic_shield", "Magic Shield", "First time this card would be Destroyed, it is not.", "Pale bluey white", "Protection seal"],
	["dimension_traveller", "Dimension Traveller", "First time this card is Exhausted, move it to the bottom of Spent.", "Two purpley colurs mixed", "Nether seal"],
	["gold_stash", "Gold Stash", "First time this card is played, gain 25 Gold.", "Coin", "Shiny seal"],
	["replay", "Replay", "First time this cards effect is activated, replay that effect (excludes Ongoing Effects)", "Grey", "Repeat seal"],
]
const UNITS_ONLY := ["elemental", "cursed_idol", "dead_mans_switch"]
const CAMPAIGN_ONLY := ["gold_stash", "replay"]

const BASIC := 110             # Basic Mage (Fire): no effect
const EFFECT_UNIT := 76        # a Unit with an On Summon effect
const SPELL := 83              # Rune Stone
const TRAP := 86               # Medic trap
const POWER := 166             # Saboteurs' Guild
const FUSION := 189            # Owlbear Druid (Extra Deck)


func _deck() -> Array:
	var d := [EFFECT_UNIT, SPELL, TRAP, POWER, FUSION]
	for i in 15:
		d.append(BASIC)
	return d


## A campaign rest room (Upgrade offered) on `_deck()` with plenty of gold.
func _rest(seed_value: int = 3) -> Series:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": 1, "names": ["Ana", "Bot"], "mode": "campaign", "deck_mode": "starter",
		"campaign_room": {"kind": "rest", "hp": 60, "max_hp": 60, "gold": 5000, "decks": [_deck(), []], "upgrades": [[], []],
			"rewards": ["duplicate", "upgrade", "heal"]}})
	return s


## A plain series at the rewards stage with `_deck()` in seat 0.
func _series(seed_value: int = 3) -> Series:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	s._set_deck(0, _deck())
	s.rewards[0]["left"] = 5000
	return s


# ---------------------------------------------------------------- data and wording

func test_the_data_holds_the_csv_upgrades_in_order_with_their_wording() -> void:
	# Act
	var keys := CardUpgrades.keys()
	# Assert
	assert_array(keys).is_equal(CSV.map(func(r): return r[0]))
	for r in CSV:
		var d := CardUpgrades.def_of(r[0])
		assert_str(String(d["name"])).is_equal(r[1])
		assert_str(String(d["text"])).is_equal(r[2])
		assert_str(String(d["colour"])).is_equal(r[3])
		assert_str(String(d["icon"])).is_equal(r[4])
		assert_dict(CardUpgrades.info(r[0])).is_equal({"key": r[0], "name": r[1], "text": r[2]})
		assert_str(CardStamps.text_of(r[0])).is_equal(r[2])


func test_every_upgrade_has_valid_seal_colours_and_a_trigger() -> void:
	for r in CSV:
		var cols := CardUpgrades.colours(r[0])
		assert_bool(cols.is_empty()).override_failure_message(r[0]).is_false()
		for c in cols:
			assert_bool(Color.html_is_valid(String(c))).override_failure_message("%s %s" % [r[0], c]).is_true()
		assert_str(String(CardUpgrades.def_of(r[0])["trigger"])).override_failure_message(r[0]).is_not_empty()
	# Mixed seals (Rainbow, Explosion, Nether, Coin) carry several colours.
	for k in ["elemental", "dead_mans_switch", "dimension_traveller", "gold_stash"]:
		assert_int(CardUpgrades.colours(k).size()).override_failure_message(k).is_greater(1)


func test_amounts_agree_with_the_wording() -> void:
	assert_int(CardUpgrades.amount("economy")).is_equal(1)
	assert_int(CardUpgrades.amount("vitality")).is_equal(10)
	assert_int(CardUpgrades.amount("empower")).is_equal(4)
	assert_int(CardUpgrades.amount("supplies")).is_equal(2)
	assert_int(CardUpgrades.amount("cursed_idol")).is_equal(6)
	assert_int(CardUpgrades.amount("gold_stash")).is_equal(25)


# ---------------------------------------------------------------- restrictions

func test_innate_is_never_on_an_extra_deck_card_and_economy_never_on_a_trap() -> void:
	assert_bool(CardUpgrades.allowed_on(FUSION, "innate")).is_false()
	assert_bool(CardUpgrades.allowed_on(BASIC, "innate")).is_true()
	assert_bool(CardUpgrades.allowed_on(TRAP, "economy")).is_false()
	assert_bool(CardUpgrades.allowed_on(SPELL, "economy")).is_true()


func test_this_unit_upgrades_are_on_units_only() -> void:
	for k in UNITS_ONLY:
		for id in [BASIC, EFFECT_UNIT, FUSION]:
			assert_bool(CardUpgrades.allowed_on(id, k)).override_failure_message("%s on %d" % [k, id]).is_true()
		for id in [SPELL, TRAP, POWER]:
			assert_bool(CardUpgrades.allowed_on(id, k)).override_failure_message("%s on %d" % [k, id]).is_false()
		assert_bool(k in CardStamps.allowed_for("spell")).is_false()
		assert_bool(k in CardStamps.allowed_for("basic_unit")).is_true()


func test_campaign_only_upgrades_are_offered_only_in_the_campaign() -> void:
	for k in CAMPAIGN_ONLY:
		assert_bool(CardUpgrades.campaign_only(k)).is_true()
		assert_bool(k in CardUpgrades.available(EFFECT_UNIT, [])).override_failure_message(k).is_false()
		assert_bool(k in CardUpgrades.available(EFFECT_UNIT, [], true)).override_failure_message(k).is_true()
		assert_bool(k in CardStamps.allowed_for("unit")).is_false()
		assert_bool(k in CardStamps.allowed_for("unit", true)).is_true()
	# A copy may keep them (a campaign deck): only offers are filtered.
	assert_array(CardUpgrades.normalise(EFFECT_UNIT, ["replay", "gold_stash"])).is_equal(["gold_stash", "replay"])


func test_replay_needs_an_effect_that_can_be_activated() -> void:
	assert_bool(CardUpgrades.allowed_on(BASIC, "replay")).is_false()
	for id in [EFFECT_UNIT, SPELL, TRAP]:
		assert_bool(CardUpgrades.allowed_on(id, "replay")).override_failure_message(str(id)).is_true()
	assert_bool("replay" in CardUpgrades.available(BASIC, [], true)).is_false()


func test_the_other_upgrades_may_sit_on_any_card() -> void:
	for k in ["vitality", "empower", "tag_team", "supplies", "magic_shield", "dimension_traveller"]:
		for id in [BASIC, EFFECT_UNIT, SPELL, TRAP, POWER, FUSION]:
			assert_bool(CardUpgrades.allowed_on(id, k)).override_failure_message("%s on %d" % [k, id]).is_true()


# ---------------------------------------------------------------- offers

func test_a_series_upgrade_roll_never_offers_campaign_or_disallowed_upgrades() -> void:
	for sd in 10:
		for i in 5:     # the effect Unit, the Spell, the Trap, the Power, the Fusion
			var s := _series(40 + sd)
			assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": i})).is_empty()
			var id := int(s.decks[0][i])
			for k in s.rewards[0]["upgrade_offer"]:
				var why := "seed %d copy %d: %s" % [40 + sd, id, k]
				assert_bool(String(k) in CAMPAIGN_ONLY).override_failure_message(why).is_false()
				assert_bool(CardUpgrades.allowed_on(id, String(k))).override_failure_message(why).is_true()


func test_the_rest_site_offers_the_campaign_only_upgrades() -> void:
	# Arrange: the effect Unit already holds every campaign upgrade but Gold Stash.
	var s := _rest()
	var all := CardUpgrades.available(EFFECT_UNIT, [], true)
	assert_bool("gold_stash" in all and "replay" in all).is_true()
	s.deck_upgrades[0][0] = all.filter(func(k): return k != "gold_stash")
	# Act
	assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": 0})).is_empty()
	# Assert
	assert_array(s.rewards[0]["upgrade_offer"]).is_equal(["gold_stash"])


func test_the_rest_site_never_offers_units_only_upgrades_for_a_spell() -> void:
	for sd in 10:
		var s := _rest(60 + sd)
		assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": 1})).is_empty()
		for k in s.rewards[0]["upgrade_offer"]:
			assert_bool(String(k) in UNITS_ONLY).override_failure_message("seed %d: %s" % [60 + sd, k]).is_false()


func test_the_series_view_says_which_copies_can_be_upgraded() -> void:
	# Arrange: the basic unit holds every series upgrade it may take; the Spell has none.
	var s := _series()
	s.deck_upgrades[0][5] = CardUpgrades.available(BASIC, [])
	# Act
	var deck: Array = s.view_for(0)["deck"]
	# Assert
	assert_bool(bool(deck[5]["upgradable"])).is_false()
	assert_bool(bool(deck[1]["upgradable"])).is_true()
	# In the campaign the basic unit can still take Gold Stash (never Replay: it has no effect).
	var r := _rest()
	r.deck_upgrades[0][5] = CardUpgrades.available(BASIC, [])
	assert_bool(bool(r.view_for(0)["deck"][5]["upgradable"])).is_true()
	r.deck_upgrades[0][5] = CardUpgrades.available(BASIC, [], true)
	assert_bool(bool(r.view_for(0)["deck"][5]["upgradable"])).is_false()


func test_a_duplicated_copy_keeps_its_campaign_upgrades() -> void:
	# Arrange
	var s := _rest()
	s.deck_upgrades[0][0] = ["gold_stash", "replay"]
	# Act
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 0})).is_empty()
	# Assert
	assert_array(s.deck_upgrades[0][-1]).is_equal(["gold_stash", "replay"])
