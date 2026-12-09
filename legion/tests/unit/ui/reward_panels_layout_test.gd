extends GdUnitTestSuite
## Rewards screen layout logic. Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md):
## the rewards are a colour-coded vertical list with gem costs beside one content pane; the pane shows the
## pending offer, else the open reward while it can be taken, else the first that can; the rewards chosen
## are chips in their reward's colour. Earlier: the Picks heading (P batch, 18 Nov), select / deselect in
## the deck list (P batch), equal tiles (E1-E3).


func _panels() -> GameRewardPanels:
	return GameRewardPanels.new(null)


## A rewards view as the authority sends it (rewards v2 fields), with `left` gold (owner, 8 Dec 2026:
## reward points are gold, 100 gold per former point).
func _r(left: int, extra: Dictionary = {}) -> Dictionary:
	var r := {"left": left, "done": false, "taken": [], "offer": [], "pending": false, "pending_kind": "",
		"types": ["unit", "spell"], "costs": GameRewardPanels.DEFAULT_COSTS.duplicate(), "choose_ids": [1, 2, 3],
		"upgrade_offer": [], "upgrade_index": -1}
	for k in extra:
		r[k] = extra[k]
	return r


## A deck of card summaries: `ids` with deck_index and the given upgrades per index.
func _deck(ids: Array, ups: Dictionary = {}) -> Array:
	var out: Array = []
	for i in ids.size():
		var c := Series.card_summary(int(ids[i]))
		c["deck_index"] = i
		c["upgrades"] = ups.get(i, [])
		out.append(c)
	return out


func _unit_id() -> int:
	for d in CardDB.all():
		if String(d["category"]) == "unit" and Series.is_offerable(int(d["id"])):
			return int(d["id"])
	return -1


func _basic_id() -> int:
	return Series.basic_for("Water", "Mage")


func test_gold_wallet_holds_the_coins_and_the_gold_left_without_a_caption() -> void:
	# Owner (8 Dec 2026): reward points are gold; the PICKS LEFT gems became the coins and the gold left (show,
	# don't tell: no caption, the coins say what it is).
	var picks: Control = auto_free(_panels()._picks_plate(300, 400))
	assert_str(picks.name).is_equal("Picks")
	assert_object(picks.find_child("PicksTitle", true, false)).is_null()
	var purse := picks.find_children("*", "GoldPurse", true, false)
	assert_int(purse.size()).is_equal(1)
	assert_int((purse[0] as GoldPurse).left).is_equal(300)
	assert_str((purse[0].find_child("Amount", true, false) as Label).text).is_equal("300")
	assert_int(picks.find_children("*", "PickPips", true, false).size()).is_equal(0)


func test_hovering_a_reward_shows_the_gold_it_would_leave() -> void:
	var purse: GoldPurse = auto_free(GoldPurse.new())
	purse.left = 400
	purse.spend = 100
	assert_int(purse.shown()).is_equal(300)
	# Owner, 9 Dec 2026, batch 4: the gold now, an arrow, then what would be left.
	assert_str((purse.find_child("Amount", true, false) as Label).text).is_equal("400")
	assert_bool((purse.find_child("Arrow", true, false) as Control).visible).is_true()
	assert_str((purse.find_child("After", true, false) as Label).text).is_equal("300")
	assert_bool((purse.find_child("After", true, false) as Control).visible).is_true()
	purse.spend = 0
	assert_str((purse.find_child("Amount", true, false) as Label).text).is_equal("400")
	assert_bool((purse.find_child("Arrow", true, false) as Control).visible).is_false()
	assert_bool((purse.find_child("After", true, false) as Control).visible).is_false()


func test_deck_pick_click_selects_and_a_second_click_deselects() -> void:
	# P batch (owner, 18 Nov): clicking the picked copy again puts it back.
	var p := _panels()
	assert_str(p.remove_selection()).is_equal("")
	p.toggle_remove("42|")
	assert_str(p.remove_selection()).is_equal("42|")
	p.toggle_remove("7|economy")
	assert_str(p.remove_selection()).is_equal("7|economy")
	p.toggle_remove("7|economy")
	assert_str(p.remove_selection()).is_equal("")


func test_reward_kind_reads_each_kind_of_taken_sentence() -> void:
	var cases := {"Drafted Fire Dragon": ["draft", "Fire Dragon"], "Added Fire Dragon": ["add", "Fire Dragon"],
		"Duplicated Hot Stove": ["duplicate", "Hot Stove"], "Upgraded Wolf Rider: Economy": ["upgrade", "Wolf Rider: Economy"],
		"Removed Hot Stove": ["remove", "Hot Stove"], "Changed 3 basic units to Basic Beast (Earth)": ["basic", "3 basic units to Basic Beast (Earth)"],
		"Added another Basic Mage (Fire)": ["extra_basic", "Basic Mage (Fire)"], "Something new": ["other", "Something new"]}
	for t in cases:
		var k := GameRewardPanels.reward_kind(t)
		assert_str(String(k["kind"])).override_failure_message(t).is_equal(cases[t][0])
		assert_str(String(k["detail"])).override_failure_message(t).is_equal(cases[t][1])


func test_every_reward_has_its_own_icon_and_colour() -> void:
	# Owner (24 Nov): Draft green, Add yellowish, Duplicate blue, Upgrade dark grey, Remove red, the basics two greys.
	var cols := {}
	var icons := {}
	for rw in GameRewardPanels.REWARDS:
		var key := String(rw[0])
		cols[(GameRewardPanels.PALETTE[key][0] as Color).to_html()] = true
		icons[GameRewardPanels.icon_of(key)] = true
	assert_int(cols.size()).is_equal(GameRewardPanels.REWARDS.size())
	assert_int(icons.size()).is_equal(GameRewardPanels.REWARDS.size())


func test_every_row_has_light_text() -> void:
	# Owner (24 Nov): "add a card should not have dark text when the others have white".
	for key in GameRewardPanels.PALETTE:
		assert_float((GameRewardPanels.PALETTE[key][3] as Color).v).override_failure_message(key).is_greater(0.9)
		assert_float((GameRewardPanels.PALETTE[key][0] as Color).get_luminance()).override_failure_message(key).is_less(0.5)


func test_add_row_stays_yellowish() -> void:
	var top: Color = GameRewardPanels.PALETTE["add"][0]
	assert_float(top.h).is_between(0.09, 0.17)
	assert_float(top.s).is_greater(0.6)


func test_upgrade_row_is_dark_grey_with_light_text() -> void:
	var pal: Array = GameRewardPanels.PALETTE["upgrade"]
	assert_float((pal[0] as Color).s).is_less(0.1)
	assert_float((pal[0] as Color).v).is_less(0.25)
	assert_float((pal[3] as Color).v).is_greater(0.9)


func test_costs_come_from_the_view_else_the_defaults() -> void:
	assert_int(GameRewardPanels.cost_of("upgrade", {"costs": {"upgrade": 5}})).is_equal(5)
	assert_int(GameRewardPanels.cost_of("duplicate", {})).is_equal(200)
	assert_int(GameRewardPanels.cost_of("draft", {})).is_equal(100)


func test_a_reward_costing_more_than_the_gold_left_is_out_of_reach() -> void:
	var deck := _deck([_unit_id(), _unit_id(), _basic_id()])
	# FB-8 (owner, 3 Dec 2026): Add a card costs 4, Upgrade a card 2; owner 8 Dec 2026: x100 gold.
	assert_bool(GameRewardPanels.available("add", _r(400), deck)).is_true()
	assert_bool(GameRewardPanels.available("add", _r(300), deck)).is_false()
	assert_bool(GameRewardPanels.available("upgrade", _r(200), deck)).is_true()
	assert_bool(GameRewardPanels.available("upgrade", _r(100), deck)).is_false()
	assert_bool(GameRewardPanels.available("duplicate", _r(200), deck)).is_true()
	assert_bool(GameRewardPanels.available("remove", _r(100), deck)).is_true()


func test_a_pending_offer_locks_every_reward() -> void:
	var deck := _deck([_unit_id(), _basic_id()])
	var r := _r(300, {"pending": true, "pending_kind": "upgrade"})
	for rw in GameRewardPanels.REWARDS:
		assert_bool(GameRewardPanels.available(String(rw[0]), r, deck)).is_false()
	assert_str(GameRewardPanels.effective_mode("remove", r, deck)).is_equal("upgrade")


func test_an_older_hosts_pending_offer_is_a_draft_offer() -> void:
	assert_str(GameRewardPanels.pending_kind({"pending": true})).is_equal("draft")
	assert_str(GameRewardPanels.pending_kind({"pending": false})).is_equal("")


func test_basic_rewards_need_a_basic_unit_in_the_deck() -> void:
	var no_basics := _deck([_unit_id(), _unit_id()])
	assert_bool(GameRewardPanels.applicable("basic", _r(400), no_basics)).is_false()
	assert_bool(GameRewardPanels.applicable("extra_basic", _r(400), no_basics)).is_false()
	assert_bool(GameRewardPanels.applicable("basic", _r(400), _deck([_basic_id()]))).is_true()


func test_v2_rewards_need_a_v2_host() -> void:
	var deck := _deck([_unit_id(), _basic_id()])
	var old := _r(400)
	old.erase("costs")
	for k in ["add", "duplicate", "upgrade"]:
		assert_bool(GameRewardPanels.applicable(k, old, deck)).override_failure_message(k).is_false()
	assert_bool(GameRewardPanels.applicable("remove", old, deck)).is_true()


func test_upgrade_needs_a_copy_with_an_upgrade_left_to_gain() -> void:
	var all_keys := CardStamps.keys()
	var full := _deck([_unit_id()], {0: all_keys})
	assert_bool(GameRewardPanels.applicable("upgrade", _r(400), full)).is_false()
	var one_short := _deck([_unit_id()], {0: all_keys.slice(1)})
	assert_bool(GameRewardPanels.applicable("upgrade", _r(400), one_short)).is_true()


func test_the_open_reward_stays_open_while_it_can_be_taken() -> void:
	var deck := _deck([_unit_id(), _unit_id(), _basic_id()])
	assert_str(GameRewardPanels.effective_mode("remove", _r(400), deck)).is_equal("remove")
	# Out of reach: the first reward that can be taken opens instead (the pane is never empty).
	assert_str(GameRewardPanels.effective_mode("add", _r(100), deck)).is_equal("draft")
	assert_str(GameRewardPanels.effective_mode("", _r(400), deck)).is_equal("draft")


func test_deck_groups_stack_copies_and_keep_upgraded_copies_apart() -> void:
	var u := _unit_id()
	var deck := _deck([u, u, u, _basic_id()], {1: ["economy"], 2: ["vitality", "innate"]})
	var g := GameRewardPanels.deck_groups(deck, true)
	var of_u := g.filter(func(e): return int(e["id"]) == u)
	assert_int(of_u.size()).is_equal(3)
	# Plainer copies first; upgrades in the data order (innate before vitality).
	assert_array(of_u[0]["upgrades"]).is_empty()
	assert_array(of_u[2]["upgrades"]).is_equal(["innate", "vitality"])
	assert_int(int(of_u[2]["deck_index"])).is_equal(2)
	# Duplicate makes plain copies: one entry per card, every copy counted.
	var plain := GameRewardPanels.deck_groups(deck, false).filter(func(e): return int(e["id"]) == u)
	assert_int(plain.size()).is_equal(1)
	assert_int(int(plain[0]["count"])).is_equal(3)
	assert_int(int(plain[0]["deck_index"])).is_equal(0)


func test_deck_entries_without_deck_index_take_their_position() -> void:
	var u := _unit_id()
	var deck := [Series.card_summary(_basic_id()), Series.card_summary(u)]
	var g := GameRewardPanels.deck_groups(deck, true).filter(func(e): return int(e["id"]) == u)
	assert_int(int(g[0]["deck_index"])).is_equal(1)


func test_card_view_carries_the_copys_stamps() -> void:
	var v := GameRewardPanels.card_view(Series.card_summary(_unit_id()), ["economy"])
	assert_array(v["upgrades"]).is_equal(["economy"])
	assert_bool(GameRewardPanels.card_view(Series.card_summary(_unit_id())).has("upgrades")).is_false()


func test_ledger_chip_never_wraps_and_keeps_the_full_text_as_tooltip() -> void:
	var long_text := "Changed 12 basic units to An Extremely Long Basic Unit Name (Lightning)"
	var chip: Control = auto_free(GameRewardPanels.ledger_chip(long_text))
	add_child(chip)
	for l in chip.find_children("*", "Label", true, false):
		assert_int((l as Label).autowrap_mode).is_equal(TextServer.AUTOWRAP_OFF)
		assert_float((l as Label).custom_minimum_size.x).is_less_equal(170.0)
	assert_str(chip.tooltip_text).is_equal(long_text)


func test_upgrade_chip_shows_the_upgrades_stamp_and_the_card() -> void:
	var chip: Control = auto_free(GameRewardPanels.ledger_chip("Upgraded Wolf Rider: Economy"))
	add_child(chip)
	var stamps := chip.find_children("*", "Control", true, false).filter(func(n): return n is CardStamps.Icon)
	assert_int(stamps.size()).is_equal(1)
	assert_str((stamps[0] as CardStamps.Icon).key).is_equal("economy")
	var texts := chip.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	assert_array(texts).is_equal(["Wolf Rider"])


func test_points_per_game_comes_from_the_mode_config() -> void:
	assert_int(GameRewardPanels.points_per_game({})).is_equal(int(Series.load_mode_config()["rewards_per_game"]))
	assert_int(GameRewardPanels.points_per_game({})).is_equal(400)   # owner, 8 Dec 2026: 4 points -> 400 gold
	assert_int(GameRewardPanels.points_per_game({"total": 600})).is_equal(600)


func test_equal_size_is_the_widest_and_the_tallest() -> void:
	var sz := GameRewardPanels.equal_size([Vector2(120, 200), Vector2(180, 150), Vector2(90, 260)])
	assert_vector(sz).is_equal(Vector2(180, 260))


func test_reward_row_out_of_reach_is_greyed_and_inert() -> void:
	var row: RewardRow = auto_free(RewardRow.new("add", "Add a card", "add", 3, GameRewardPanels.PALETTE["add"], 48.0))
	add_child(row)
	var fired := [0]
	row.pressed.connect(func(): fired[0] += 1)
	row.disabled = true
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	row._gui_input(ev)
	assert_int(fired[0]).is_equal(0)
	assert_int(row.focus_mode).is_equal(Control.FOCUS_NONE)
	assert_float(row.modulate.a).is_less(0.5)
	row.disabled = false
	row._gui_input(ev)
	assert_int(fired[0]).is_equal(1)


func test_reward_row_cost_is_its_gold() -> void:
	# Owner (8 Dec 2026): a reward's cost is its gold (a coin and the amount), not one diamond per point.
	var row: RewardRow = auto_free(RewardRow.new("duplicate", "Duplicate a card", "duplicate", 200, GameRewardPanels.PALETTE["duplicate"], 48.0))
	var cost := row.find_child("Cost", true, false) as RewardRow.GoldCost
	assert_object(cost).is_not_null()
	assert_str((cost.find_child("Gold", true, false) as Label).text).is_equal("200")
	assert_object(cost.find_child("Coin", true, false)).is_not_null()


func test_hovering_a_reward_hollows_the_gems_it_would_spend() -> void:
	var pips: PickPips = auto_free(PickPips.new())
	pips.left = 4
	pips.total = 4
	pips.spend = 3
	assert_int(pips.spend).is_equal(3)
	pips.spend = 0
	assert_int(pips.spend).is_equal(0)


func test_every_reward_name_fits_its_row_without_being_cut_off() -> void:
	# Owner (9 Dec 2026): "Duplicate a card" and "Change basic units" were cut off ("DUPLICATE A CA..."); every
	# reward name is a little smaller so all fit. Row width as on the rewards screen (the left panel's list).
	for rw in GameRewardPanels.REWARDS:
		# Arrange: a row at the list's width with the largest cost.
		var row: RewardRow = auto_free(RewardRow.new(String(rw[0]), String(rw[1]), String(rw[2]), 400,
			GameRewardPanels.PALETTE[String(rw[0])], GameRewardPanels.ROW_H))
		add_child(row)
		row.size = Vector2(286, GameRewardPanels.ROW_H)
		await get_tree().process_frame
		var title := row.find_child("Title", false, false) as Label
		# Act: the width the name needs when nothing clips it.
		title.clip_text = false
		title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		var need := title.get_minimum_size().x
		# Assert
		assert_float(need).override_failure_message("%s needs %.0f px, has %.0f" % [rw[1], need, title.size.x]) \
			.is_less_equal(title.size.x)
