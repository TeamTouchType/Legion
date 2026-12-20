extends GdUnitTestSuite
## Owner, 11 Dec 2026 (group K): "in the dev build in the card list/deck builder if you hold backtick and click on a card
## it should remove all copies of it and reset all unlock progress (make sure this is not exported in the playtest and
## live builds)". CardCollection.dev_reset wipes the card (copies, mastery, borders, icon, chosen border, deck variant
## choices) and survives the cloud merge (reset counts); DevCardReset is the click (DevMode gate + backtick held) in the
## card list and the deck builder, with its dev toast, and the normal click does not run.

const COLL := "user://test_dev_card_reset.json"
const GEMS := "user://test_dev_card_reset_gems.cfg"
const UNIT := 7       # Tag Team - B
const SPELL := 80     # Wings of Aurenthor
const FUSION := 59    # Abysslord the Tidecaller


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f.close()
	CardCollection.PATH = COLL
	PlayerProfile.path_override = GEMS
	_wipe()
	DevMode.override = 1
	DevCardReset.held_override = -1
	MasteryWatch.reset()
	CardDB.ensure_loaded()


func after_test() -> void:
	CardInspector.close_all()
	DevMode.override = -1
	DevCardReset.held_override = -1
	MasteryWatch.reset()
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _wipe() -> void:
	for p in [COLL, COLL + ".tmp", GEMS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## Card UNIT owned twice (one holo), mastery to tier 3, Silver border chosen, a deck using its holo copy.
func _well_used_unit() -> void:
	CardCollection.grant(UNIT)
	CardCollection.grant(UNIT, "holo")
	var t3: Dictionary = CardCollection.tiers()[2]
	CardCollection.record_plays({UNIT: int(t3["plays"])})
	for i in int(t3["wins"]):
		CardCollection.record_win([UNIT], "g:fixture:%d" % i)
	assert_bool(CardCollection.set_border(UNIT, "silver")).is_true()
	DeckStore.save_deck("Mine", [UNIT, UNIT, SPELL], null, 0, {str(UNIT): ["holo", "common"]})


# ------------------------------------------------------------------------------------------------------------- gate

func test_the_gate_is_false_in_a_non_dev_build() -> void:
	# Arrange: a playtest / live build (not the editor, not a "-dev" executable), backtick held, a card owned
	DevMode.override = 0
	DevCardReset.held_override = 1
	CardCollection.grant(UNIT)
	# Act / Assert: nothing is armed, the click hook does nothing, the API refuses
	assert_bool(DevCardReset.armed()).is_false()
	assert_bool(DevCardReset.try_click(UNIT, null)).is_false()
	assert_dict(CardCollection.dev_reset(UNIT)).is_empty()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	# The real channel rule: only the editor or a "<name>-dev[-<version>]" executable is the dev build.
	for exe in ["C:/Games/Legion-playtest-0.8.20.exe", "C:/Games/Legion.exe",
			"/Applications/Legion-playtest-0.8.20.app/Contents/MacOS/Legion-playtest"]:
		assert_bool(DevMode.detect(false, exe)).override_failure_message(exe).is_false()
	assert_bool(DevMode.detect(false, "C:/Games/Legion-dev-0.8.20.exe")).is_true()


func test_the_gate_needs_backtick_held_in_the_dev_build() -> void:
	DevCardReset.held_override = 0
	assert_bool(DevCardReset.armed()).is_false()
	assert_bool(DevCardReset.try_click(UNIT, null)).is_false()
	DevCardReset.held_override = 1
	assert_bool(DevCardReset.armed()).is_true()


func test_backtick_is_read_from_the_keyboard() -> void:
	# Arrange: the real key state (no override)
	var down := InputEventKey.new()
	down.keycode = KEY_QUOTELEFT
	down.physical_keycode = KEY_QUOTELEFT
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	var held := DevCardReset.armed()
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	# Assert
	assert_bool(held).is_true()
	assert_bool(DevCardReset.armed()).is_false()


# ------------------------------------------------------------------------------------------------------- dev_reset

func test_dev_reset_wipes_copies_mastery_borders_icon_and_deck_variants() -> void:
	# Arrange
	_well_used_unit()
	MasteryWatch.prime()
	var before := CardCollection.mastery(UNIT)
	# Act
	var r := CardCollection.dev_reset(UNIT)
	# Assert: what went is reported
	assert_int(int(r["copies"])).is_equal(2)
	assert_int(int(r["tier"])).is_equal(3)
	assert_int(int(r["plays"])).is_equal(int(before["plays"]))
	assert_int(int(r["wins"])).is_equal(int(before["wins"]))
	assert_str(String(r["border"])).is_equal("silver")
	assert_int(int(r["decks"])).is_equal(1)
	# ... and it is gone, also after a reload
	CardCollection.reset_cache()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)
	assert_int(CardCollection.tier(UNIT)).is_equal(0)
	assert_array(CardCollection.unlocked_borders(UNIT)).is_equal(["standard"])
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")
	assert_bool(CardCollection.snapshot()["borders"].has(str(UNIT))).is_false()
	assert_bool(CardCollection.icon_unlocked(UNIT)).is_false()
	assert_array(CardCollection.unlocked_icon_ids()).not_contains([UNIT])
	# The deck keeps the card, without its variant choices
	var deck: Dictionary = DeckStore.list()[0]
	assert_array(deck["cards"]).is_equal([UNIT, UNIT, SPELL])
	assert_bool((deck["variants"] as Dictionary).has(str(UNIT))).is_false()
	# A new climb is announced from the start (the watch forgot the old tier 3)
	CardCollection.grant(UNIT)
	CardCollection.record_play(UNIT)
	assert_array(MasteryWatch.take().map(func(e): return int(e["tier"]))).is_equal([1])


func test_dev_reset_leaves_other_cards_alone() -> void:
	_well_used_unit()
	CardCollection.grant(FUSION, "gilded")
	CardCollection.record_play(FUSION)
	CardCollection.dev_reset(UNIT)
	assert_int(CardCollection.owned_count(FUSION)).is_equal(1)
	assert_int(CardCollection.mastery(FUSION)["plays"]).is_equal(1)


# ------------------------------------------------------------------------------------------------------------ cloud

func test_a_reset_is_not_undone_by_the_cloud_backup() -> void:
	# Arrange: the cloud holds the card's old record (an older backup, or an older game version without reset counts)
	_well_used_unit()
	var backup := CardCollection.snapshot()
	CardCollection.dev_reset(UNIT)
	# Act
	CardCollection.merge(backup)
	var old_client := backup.duplicate(true)
	old_client.erase("resets")
	CardCollection.merge(old_client)
	# Assert
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_int(CardCollection.tier(UNIT)).is_equal(0)
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")
	assert_int(int(CardCollection.snapshot()["resets"][str(UNIT)])).is_equal(1)


func test_another_devices_reset_wins_over_this_devices_old_record() -> void:
	# Arrange: this device still has the card; the cloud copy was reset elsewhere and has a new copy bought since
	_well_used_unit()
	var remote := {"copies": [{"uid": "after_reset", "id": UNIT, "finish": "foil"}], "mastery": {}, "borders": {},
		"won": [], "resets": {str(UNIT): 1}}
	# Act
	assert_bool(CardCollection.merge(remote)).is_true()
	# Assert: only the copy bought after the reset is left; the old mastery and border are gone
	assert_array(CardCollection.copies_of(UNIT).map(func(c): return c["uid"])).is_equal(["after_reset"])
	assert_int(CardCollection.tier(UNIT)).is_equal(0)
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")


func test_equal_reset_counts_merge_as_usual() -> void:
	# Both sides saw the reset: a copy bought after it on either side is kept (union), counters take the max.
	CardCollection.dev_reset(UNIT)
	CardCollection.grant(UNIT)
	CardCollection.record_play(UNIT)
	var remote := {"copies": [{"uid": "other_device", "id": UNIT}], "mastery": {str(UNIT): {"plays": 4, "wins": 0}},
		"resets": {str(UNIT): 1}}
	CardCollection.merge(remote)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(2)
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(4)


func test_hostile_reset_counts_are_dropped() -> void:
	var st := CardCollection.clean({"resets": {"x": 3, str(UNIT): -2, str(SPELL): "9", str(FUSION): 2}})
	assert_dict(st["resets"]).is_equal({str(FUSION): 2})


# --------------------------------------------------------------------------------------------------------- the UI

## `c` laid out in a 1600 x 1000 host.
func _laid_out(c: Control) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		await get_tree().process_frame
	return c


func _toast(root: Node) -> DevCardReset.ResetToast:
	return root.find_child(DevCardReset.ResetToast.NODE_NAME, true, false) as DevCardReset.ResetToast


func test_card_list_backtick_click_resets_without_customising() -> void:
	# Arrange
	_well_used_unit()
	var screen: CardListScreen = await _laid_out(CardListScreen.new())
	DevCardReset.held_override = 1
	# Act: the grid's click (what CardWidget.pressed calls)
	screen.browser._on_click(UNIT)
	await get_tree().process_frame
	# Assert: reset, no Customise Card screen, the toast names the card and what went
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_object(screen.customise).is_null()
	var t := _toast(screen.get_parent())
	assert_object(t).is_not_null()
	assert_str(t.name_label.text).is_equal(String(CardDB.get_def(UNIT)["name"]))
	var t3: Dictionary = CardCollection.tiers()[2]
	var wins := "%d win%s" % [int(t3["wins"]), "" if int(t3["wins"]) == 1 else "s"]
	assert_str(t.detail_label.text).is_equal("2 copies · Tier 3 · %d plays · %s · Silver border · 1 deck" % [
		int(t3["plays"]), wins])
	# The list follows: the card is locked again
	assert_bool(OwnershipUi.is_locked(UNIT)).is_true()


func test_card_list_backtick_click_on_a_locked_card_buys_nothing() -> void:
	GemBank.add(5000)
	var screen: CardListScreen = await _laid_out(CardListScreen.new())
	DevCardReset.held_override = 1
	screen.browser._on_click(SPELL)
	await get_tree().process_frame
	assert_int(CardCollection.owned_count(SPELL)).is_equal(0)
	assert_int(GemBank.total()).is_equal(5000)
	assert_str(_toast(screen.get_parent()).detail_label.text).is_equal("Nothing to reset")


func test_card_list_click_outside_the_dev_build_is_the_normal_click() -> void:
	# A playtest / live build with backtick held: the owned card opens Customise Card, nothing is reset.
	CardCollection.grant(UNIT)
	DevMode.override = 0
	DevCardReset.held_override = 1
	var screen: CardListScreen = await _laid_out(CardListScreen.new())
	screen.browser._on_click(UNIT)
	await get_tree().process_frame
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	assert_object(screen.customise).is_not_null()
	assert_object(_toast(screen.get_parent())).is_null()


func test_deck_builder_backtick_clicks_reset_without_adding_or_removing() -> void:
	# Arrange: two copies owned, both in the working deck
	CardCollection.grant(UNIT)
	CardCollection.grant(UNIT)
	CardCollection.grant(SPELL)
	var db: DeckBuilder = await _laid_out(DeckBuilder.new())
	assert_int(db.add_card(UNIT, 2)).is_equal(2)
	await get_tree().process_frame
	DevCardReset.held_override = 1
	# Act: a click on a deck card, then on a catalogue card
	db._on_tile_clicked(UNIT, db.deck_tiles_of(UNIT)[0])
	db.browser._on_click(SPELL)
	await get_tree().process_frame
	# Assert: both reset, the deck neither lost nor gained a card
	assert_int(int(db.counts.get(UNIT, 0))).is_equal(2)
	assert_bool(db.counts.has(SPELL)).is_false()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_int(CardCollection.owned_count(SPELL)).is_equal(0)
	assert_str(_toast(db.get_parent()).name_label.text).is_equal(String(CardDB.get_def(SPELL)["name"]))
	assert_int(db.get_parent().find_children(DevCardReset.ResetToast.NODE_NAME, "", true, false).size()).is_equal(1)
