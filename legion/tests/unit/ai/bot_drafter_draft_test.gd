extends GdUnitTestSuite
## Bot deck building (owner, 8 Dec 2026): the draft. The bot opens every category's offer before it
## picks, takes the best card across all open offers given what it already holds, chooses its basic
## unit's Type and Race and the draft bonus card to suit its picks, and only ever sends legal commands.

const BOT := 1
const ABYSSLORD := 59          # Fusion: Mage Unit + Water Unit
const GOJIRUN := 142           # Fusion: Dragon Unit + Lightning Unit
const BASIC_DRAGON_LIGHTNING := 131
const LEGENDARY_SWORDSMAN := 97   # Arcane, 4 Runes
const BOOM := 175              # Arcane, 3 Runes
const ARCANE_SANCT := 91       # Power: apply 1 Rune every turn
const ELEMENTAL_MASTERY := 88  # Power, no Rune
const OPTIONS := 168           # Power: draw a card, then discard a card
const LONE_WARRIOR := 38       # Unit, cost 2, 24/16
const GORD := 39               # Unit, cost 1, 14/10
const FUSION_CONFIGURATION := 82
const RUNE_STONE := 83


func _draft_series(seed_value: int) -> Series:
	var s := Series.new()
	s.setup({"seed": seed_value, "deck_mode": "draft", "names": ["A", "B"]})
	return s


## Lets the bot draft until its deck is locked in; returns the commands it sent.
func _run_bot_draft(s: Series, drafter: BotDrafter) -> Array:
	var sent := []
	for i in 80:
		var cmd := drafter.series_command(s)
		if cmd.is_empty():
			break
		sent.append(cmd)
		assert_str(s.submit(BOT, cmd)).override_failure_message("refused %s" % cmd).is_empty()
	return sent


func _drafter(seed_value: int = 1) -> BotDrafter:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return BotDrafter.new(BOT, r)


## A draft state with the given picks and offers (every listed category has one pick left).
func _state(picked: Array, offers: Dictionary) -> Dictionary:
	var left := {}
	for cat in offers:
		left[cat] = 1
	return {"picked": picked, "offers": offers, "left": left, "current": offers.keys()[0], "basic": Series.default_basic(), "step": picked.size()}


func test_opening_a_category_only_shows_its_offer_and_offers_persist() -> void:
	# Arrange
	var s := _draft_series(3)
	assert_str(s.submit(BOT, {"t": "draft_category", "category": "unit"})).is_empty()
	var unit_offer: Array = s.draft[BOT]["offer"].duplicate()
	var rng_state := s.rng.state
	# Act
	assert_str(s.submit(BOT, {"t": "draft_category", "category": "spell"})).is_empty()
	var opened_spell := s.rng.state != rng_state
	assert_str(s.submit(BOT, {"t": "draft_category", "category": "unit"})).is_empty()
	# Assert: the unit offer came back unchanged, nothing was picked and no count changed.
	assert_bool(opened_spell).is_true()
	assert_array(s.draft[BOT]["offer"]).is_equal(unit_offer)
	assert_int(int(s.draft[BOT]["step"])).is_equal(0)
	assert_array(s.draft[BOT]["picked"]).is_empty()
	assert_int(int(s.draft[BOT]["left"]["spell"])).is_equal(int(s.cfg["draft"]["quota"]["spell"]))


func test_bot_opens_every_category_before_its_first_pick() -> void:
	# Arrange
	var s := _draft_series(5)
	var drafter := _drafter()
	var opened := []
	# Act
	for i in 20:
		var cmd := drafter.series_command(s)
		if String(cmd["t"]) == "draft_pick":
			break
		assert_str(String(cmd["t"])).is_equal("draft_category")
		opened.append(String(cmd["category"]))
		assert_str(s.submit(BOT, cmd)).is_empty()
	# Assert: every category with picks has an offer before the first pick.
	for cat in Series.draft_order_default(s.cfg["draft"]["quota"]):
		assert_bool(s.draft[BOT]["offers"].has(cat)).override_failure_message("no %s offer" % cat).is_true()
	assert_array(s.draft[BOT]["picked"]).is_empty()


func test_bot_takes_the_rune_source_across_categories_when_it_holds_arcane_units() -> void:
	# Arrange: the same Power and Unit offers, with and without Arcane units already drafted.
	var offers := {"unit": [LONE_WARRIOR, GORD, TB.WATER], "power": [ELEMENTAL_MASTERY, ARCANE_SANCT, OPTIONS]}
	var with_arcane := _state([LEGENDARY_SWORDSMAN, BOOM], offers)
	var without := _state([], offers)
	# Act
	var a := _drafter().best_pick(with_arcane, [FUSION_CONFIGURATION], 3)
	var b := _drafter().best_pick(without, [FUSION_CONFIGURATION], 3)
	# Assert: the Rune Power only when it feeds the Arcane units.
	assert_int(int(a["id"])).is_equal(ARCANE_SANCT)
	assert_str(String(a["category"])).is_equal("power")
	assert_int(int(b["id"])).is_not_equal(ARCANE_SANCT)


func test_basic_unit_is_chosen_to_supply_the_fusion_materials() -> void:
	# Arrange: a Fusion that needs a Dragon Unit and a Lightning Unit, and the default Water Mage basic.
	var cards := [GOJIRUN, LONE_WARRIOR]
	# Act
	var build := BotDrafter.best_build(cards, [FUSION_CONFIGURATION, RUNE_STONE], 3, Series.default_basic())
	# Assert
	assert_int(int(build["basic"])).is_equal(BASIC_DRAGON_LIGHTNING)


func test_draft_bonus_follows_the_extra_deck_route() -> void:
	# Arrange / Act
	var fusion := BotDrafter.best_build([ABYSSLORD, LONE_WARRIOR], [FUSION_CONFIGURATION, RUNE_STONE], 3, Series.default_basic())
	var arcane := BotDrafter.best_build([LEGENDARY_SWORDSMAN, LONE_WARRIOR], [FUSION_CONFIGURATION, RUNE_STONE], 3, Series.default_basic())
	# Assert
	assert_int(int(fusion["bonus"])).is_equal(FUSION_CONFIGURATION)
	assert_int(int(arcane["bonus"])).is_equal(RUNE_STONE)


func test_bot_completes_its_draft_with_legal_commands_and_confirms() -> void:
	for seed_value in [1, 2, 3, 4]:
		# Arrange
		var s := _draft_series(seed_value)
		# Act
		var sent := _run_bot_draft(s, _drafter(seed_value))
		# Assert
		assert_bool(s.deck_ready[BOT]).is_true()
		var total := 0
		for cat in s.cfg["draft"]["quota"]:
			total += int(s.cfg["draft"]["quota"][cat])
		assert_int(int(s.draft[BOT]["picked"].size())).is_equal(total)
		assert_str(String(sent[-1]["t"])).is_equal("draft_confirm")
		assert_int(int(s.draft[BOT]["bonus"])).is_not_equal(-1)


func test_bot_changes_its_basic_unit_before_confirming_when_another_fits_better() -> void:
	# Arrange: a one-pick draft of a Dragon + Lightning Fusion.
	var s := Series.new()
	s.setup({"seed": 7, "deck_mode": "draft", "draft_quota": {"unit": 0, "spell": 0, "trap": 0, "power": 0, "extra": 1}})
	s.draft[BOT]["offers"]["extra"] = [GOJIRUN]
	s.draft[BOT]["current"] = "extra"
	s.draft[BOT]["offer"] = [GOJIRUN]
	# Act
	var sent := _run_bot_draft(s, _drafter())
	# Assert
	var kinds: Array = sent.map(func(c): return String(c["t"]))
	assert_bool(kinds.has("draft_basic")).is_true()
	assert_int(kinds.find("draft_basic")).is_less(kinds.find("draft_confirm"))
	assert_bool(s.decks[BOT].has(BASIC_DRAGON_LIGHTNING)).is_true()


func test_bot_draft_is_deterministic_for_a_seed() -> void:
	# Arrange
	var a := _draft_series(9)
	var b := _draft_series(9)
	# Act
	var sa := _run_bot_draft(a, _drafter(4))
	var sb := _run_bot_draft(b, _drafter(4))
	# Assert
	assert_array(sa).is_equal(sb)
	assert_array(a.decks[BOT]).is_equal(b.decks[BOT])
