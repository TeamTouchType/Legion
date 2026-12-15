extends GdUnitTestSuite
## The campaign map, owner feedback of 14 Dec 2026 (group F):
## #6 the empty deck modal's Draft cards button; #27 the appendix on the map's bar; #29 the burning room's crackle,
## shaped to the burn's length.

const CODE := "LEGN1214"

var _rm := false
var _muted := false


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_1214"
	CampaignRun.delete_save()
	CardDB.ensure_loaded()
	_rm = UIStyle.reduce_motion
	Sfx.load_settings()
	_muted = Sfx._muted
	Sfx._muted = false
	Sfx._reset_limiter()
	Sfx.debug_played.clear()


func after_test() -> void:
	UIStyle.reduce_motion = _rm
	Sfx._muted = _muted
	CampaignRun.delete_save()


func _run() -> CampaignRun:
	var r := CampaignRun.create(CODE)
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.state = "map"
	return r


func _screen(r: CampaignRun, peek: bool = false, back: String = "rewards") -> CampaignMapScreen:
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = peek
	s.peek_back = back
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	return s


# ---------------------------------------------------------------- #6 the empty deck's Draft cards

func test_the_empty_deck_modal_has_a_primary_draft_cards_button_that_opens_the_draft() -> void:
	# Arrange: a new run (no cards), on its Draft node.
	var s := _screen(CampaignRun.create(CODE))
	var asked := [0]
	s.draft_chosen.connect(func(): asked[0] += 1)
	# Act
	var m := s.show_deck()
	# Assert: the main action is the gold line button "Draft cards", the one Enter presses; the close button stays.
	var b := m.find_child("DraftCards", true, false) as GiltButton
	assert_object(b).is_not_null()
	assert_str(b.text).is_equal("Draft cards")
	assert_str(b.kind).is_equal("primary")
	assert_bool(b.has_meta(EnterKey.PRIMARY_META)).is_true()
	assert_bool(m.close_button.visible).is_true()
	assert_object(m.find_child("EmptyState", true, false)).is_not_null()
	# Pressing it closes the modal and goes to the draft.
	b.pressed.emit()
	assert_int(asked[0]).is_equal(1)
	assert_bool(m.is_queued_for_deletion() or m._closing).is_true()


func test_from_a_peek_out_of_the_draft_draft_cards_goes_back_to_it() -> void:
	var s := _screen(CampaignRun.create(CODE), true, "draft")
	var back := [0]
	s.peek_closed.connect(func(): back[0] += 1)
	var m := s.show_deck()
	var b := m.find_child("DraftCards", true, false) as GiltButton
	assert_object(b).is_not_null()
	b.pressed.emit()
	assert_int(back[0]).is_equal(1)


func test_a_peek_from_the_rewards_with_no_deck_offers_no_draft() -> void:
	var s := _screen(CampaignRun.create(CODE), true, "rewards")
	var m := s.show_deck()
	assert_object(m.find_child("DraftCards", true, false)).is_null()


# ---------------------------------------------------------------- #27 the appendix on the map

func test_the_map_bar_has_the_appendix_book_between_the_deck_and_the_menu() -> void:
	for peek in [false, true]:
		var s := _screen(_run(), peek)
		var names := s.top_bar.right_box.get_children().map(func(c): return String(c.name))
		var at := names.find("AppendixButton")
		assert_int(at).override_failure_message(str(names)).is_equal(names.find("DeckButton") + 1)
		assert_int(at).is_equal(names.find("MenuButton") - 1)
		var book := s.find_child("AppendixButton", true, false) as GameAppendix.PageTool
		# The rewards and draft bars' book: the same tool, icon, size, ring and tooltip.
		assert_object(book).is_not_null()
		assert_str(book.icon_name).is_equal("book-open")
		assert_bool(book.ringed).is_true()
		assert_str(book.tooltip_text).is_equal("Appendix")
		s.queue_free()
		await await_idle_frame()


func test_the_maps_book_opens_and_closes_the_appendix_over_the_map() -> void:
	# Arrange
	var s := _screen(_run())
	await await_idle_frame()
	var book := s.find_child("AppendixButton", true, false) as GameAppendix.PageTool
	# Act
	book.pressed.emit()
	await await_idle_frame()
	# Assert: the same rules reference (its folds), centred over the map on the veil; the book lit; the map holds still.
	assert_bool(s.appendix.is_open()).is_true()
	assert_object(s.appendix.panel.get_parent()).is_same(s)
	assert_bool(s.appendix.veil.visible).is_true()
	assert_int(s.appendix.folds.size()).is_equal(4)
	var pr := s.appendix.panel.get_rect()
	assert_float(pr.get_center().x).is_equal_approx(s.size.x / 2.0, 1.0)
	assert_bool(s._modal_open()).is_true()
	book._process(0.0)
	assert_bool(book.held).is_true()
	# A second press closes it.
	book.pressed.emit()
	assert_bool(s.appendix.is_open()).is_false()
	assert_bool(s._modal_open()).is_false()


func test_escape_closes_the_maps_appendix_before_leaving_a_peek() -> void:
	var s := _screen(_run(), true, "rewards")
	await await_idle_frame()
	var left := [0]
	s.peek_closed.connect(func(): left[0] += 1)
	s.appendix.open_box()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	s._input(esc)
	assert_int(left[0]).is_equal(0)   # the peek stays while the appendix is open


# ---------------------------------------------------------------- #29 the burn's crackle

func test_the_crackle_is_a_registered_cue_with_a_sound() -> void:
	assert_bool(Sfx.NAMES.has(CampaignMapScreen.CRACKLE)).is_true()
	assert_str(CampaignMapScreen.CRACKLE).is_equal("room_burn_crackle")
	assert_bool(Sfx.has_asset("room_burn_crackle")).is_true()
	# Never the whoosh itself (it would only double it).
	assert_str(Sfx.asset_path("room_burn_crackle")).is_not_equal(Sfx.asset_path("room_burn"))


func test_the_crackle_plays_its_own_wood_fire_take_not_the_burn_status_stand_in() -> void:
	# Owner, 14 Dec 2026: wood4 layered with wood2, mastered as room_burn_crackle.wav.
	assert_str(Sfx.asset_path("room_burn_crackle").get_file()).is_equal("room_burn_crackle.wav")
	assert_str(Sfx.asset_path("room_burn_crackle")).is_not_equal(Sfx.asset_path("status_burn"))


func test_the_burn_animation_lasts_its_flames_char_and_embers() -> void:
	# BURN_S 1.6: the char ends at 1.6 x (0.55 + 0.6) = 1.84 s, the last embers 0.9 s later.
	assert_float(CampaignMapScreen.burn_length()).is_equal_approx(2.74, 0.001)
	assert_float(CampaignMapScreen.burn_length(1.0)).is_equal_approx(1.15 + CampaignMapScreen.EMBER_LIFE, 0.001)


func test_the_crackle_rises_quickly_and_fades_more_slowly_to_end_with_the_burn() -> void:
	# A clip longer than the burn: it ends with the burn's last ember.
	var env := CampaignMapScreen.crackle_envelope(4.0)
	var rise: float = env[0]
	var fade: float = float(env[2]) - float(env[1])
	assert_float(float(env[2])).is_equal_approx(CampaignMapScreen.burn_length(), 0.001)
	assert_float(rise).is_equal_approx(CampaignMapScreen.CRACKLE_RISE, 0.001)
	assert_float(fade).is_greater(rise)   # "quick rise and slightly slower fade"
	assert_float(float(env[1])).is_greater_equal(rise)


func test_a_short_clip_fades_to_its_own_end() -> void:
	var env := CampaignMapScreen.crackle_envelope(1.2)
	assert_float(float(env[2])).is_equal_approx(1.2, 0.001)
	assert_float(float(env[1])).is_equal_approx(1.2 - CampaignMapScreen.CRACKLE_FADE, 0.001)
	# A tiny one still rises before it fades.
	var tiny := CampaignMapScreen.crackle_envelope(0.2)
	assert_float(float(tiny[1])).is_greater_equal(float(tiny[0]))
	assert_float(float(tiny[2])).is_equal_approx(0.2, 0.001)


func test_a_burning_room_plays_the_whoosh_and_the_crackle_together() -> void:
	# Arrange: a run standing on a fight room it has just done.
	UIStyle.reduce_motion = true   # the burn at once: no wait for BURN_DELAY
	var r := _run()
	var first := int(CampaignMap.floor_ids(r.map, 0)[0])
	for room in r.map["rooms"]:
		if int(room["id"]) == first:
			room["kind"] = "combat"
	r.position = first
	r.visited = [first]
	Sfx.debug_played.clear()
	# Act
	var s := _screen(r)
	await await_idle_frame()
	await await_idle_frame()
	Sfx._reset_limiter()
	Sfx.debug_played.clear()
	(s.rooms[first] as CampaignMapScreen.MapRoom).burn(CampaignMapScreen.BURN_S)
	# Assert: the crackle starts in the same moment as the whoosh.
	assert_array(Sfx.debug_played).is_equal(["room_burn", "room_burn_crackle"])


func test_the_crackle_voice_is_shaped_from_silence() -> void:
	Sfx.play_voice("select")   # the voice pool joins the tree a frame after its first sound
	await await_idle_frame()
	var v := CampaignMapScreen.play_crackle()
	assert_object(v).is_not_null()
	# It starts silent and rises to CRACKLE_DB.
	assert_float(v.volume_db).is_less(CampaignMapScreen.CRACKLE_DB - 40.0)
	await await_millis(int(CampaignMapScreen.CRACKLE_RISE * 1000.0) + 120)
	assert_float(v.volume_db).is_equal_approx(CampaignMapScreen.CRACKLE_DB, 0.5)
	v.stop()
