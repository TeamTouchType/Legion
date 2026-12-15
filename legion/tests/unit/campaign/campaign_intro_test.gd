extends GdUnitTestSuite
## The boss / elite intro (owner, 10 Dec 2026 b, #7): which rooms show it, what each shows (stable per run and room, the
## deck hook for later), and the screen's timeline on its own clock: the cutout enters, the line types in, then the screen
## waits for the player (owner, 14 Dec 2026, #9: a click, Enter or Fight goes on); Skip and Esc end it at once; a click
## while the line types completes it.

const SEED := "INTROSED"


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_intro"
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = false


## A fixture of the data file's shape (independent of the shipped lines).
func _data() -> Dictionary:
	return {"kinds": ["elite", "boss"],
		"cutouts": {"a": {"file": "a.webp"}, "b": {"file": "b.webp"}, "c": {"file": "c.webp"}},
		"decks": {"deck-x": "b"}, "deck_lines": {"deck-x": ["Mine alone."]},
		"lines": {"elite": ["E1", "E2", "E3"], "boss": ["B1", "B2"]}}


func _room_of(run: CampaignRun, kind: String) -> int:
	for r in run.map["rooms"]:
		if String(r["kind"]) == kind:
			return int(r["id"])
	return -1


# ---------------------------------------------------------------- what it shows

func test_only_elites_and_the_boss_show_the_intro() -> void:
	assert_bool(CampaignIntro.shows("elite")).is_true()
	assert_bool(CampaignIntro.shows("boss")).is_true()
	for k in ["combat", "rest", "unknown", "draft"]:
		assert_bool(CampaignIntro.shows(k)).override_failure_message(k).is_false()


func test_a_room_always_shows_the_same_cutout_and_line() -> void:
	# Arrange
	var run := CampaignRun.create(SEED)
	var id := _room_of(run, "elite")
	assert_int(id).is_not_equal(-1)
	# Act
	var a := CampaignIntro.for_room(run, id)
	var b := CampaignIntro.for_room(CampaignRun.create(SEED), id)
	# Assert: the same seed and room, the same intro; an elite's line, its deck's name.
	assert_dict(a).is_equal(b)
	assert_str(String(a["kind"])).is_equal("elite")
	assert_str(String(a["name"])).is_equal(run.enemy_name(id))
	assert_bool(String(a["line"]) in (CampaignIntro.load_data()["lines"]["elite"] as Array)).is_true()


func test_the_boss_speaks_a_boss_line() -> void:
	var run := CampaignRun.create(SEED)
	var info := CampaignIntro.for_room(run, int(run.map["boss"]))
	assert_str(String(info["kind"])).is_equal("boss")
	assert_bool(String(info["line"]) in (CampaignIntro.load_data()["lines"]["boss"] as Array)).is_true()


func test_a_fight_room_has_no_intro() -> void:
	var run := CampaignRun.create(SEED)
	assert_dict(CampaignIntro.for_room(run, _room_of(run, "combat"))).is_empty()


func test_the_draw_is_seeded_and_varies_between_rooms() -> void:
	# Arrange / act: many seeds of the fixture.
	var seen := {}
	for sd in 40:
		var info := CampaignIntro.pick(_data(), "elite", "", sd)
		assert_dict(info).is_equal(CampaignIntro.pick(_data(), "elite", "", sd))
		seen[String(info["cutout"])] = true
	# Assert: more than one cutout is drawn.
	assert_int(seen.size()).is_greater(1)


func test_a_deck_listed_in_the_data_uses_its_own_cutout_and_lines() -> void:
	# The hook for aligning the cutouts with the decks later (owner: "we will align these to the actual decks later").
	for sd in 10:
		var info := CampaignIntro.pick(_data(), "elite", "deck-x", sd)
		assert_str(String(info["cutout"])).is_equal("b")
		assert_str(String(info["line"])).is_equal("Mine alone.")
		assert_str(String(info["texture"])).is_equal(CampaignIntro.CUTOUT_DIR + "b.webp")


func test_every_cutout_in_the_data_is_in_the_game() -> void:
	var d := CampaignIntro.load_data()
	assert_int((d["cutouts"] as Dictionary).size()).is_equal(7)
	for k in d["cutouts"]:
		var path := CampaignIntro.CUTOUT_DIR + String(d["cutouts"][k]["file"])
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()
	for kind in ["elite", "boss"]:
		assert_int((d["lines"][kind] as Array).size()).is_greater_equal(5)


# ---------------------------------------------------------------- the timeline

func test_the_line_types_in_at_its_rate() -> void:
	assert_int(CampaignIntroScreen.chars_at(0.0, 40)).is_equal(0)
	assert_int(CampaignIntroScreen.chars_at(CampaignIntroScreen.TYPE_AT - 0.01, 40)).is_equal(0)
	assert_int(CampaignIntroScreen.chars_at(CampaignIntroScreen.TYPE_AT + 0.5, 40)).is_equal(int(0.5 * CampaignIntroScreen.CPS))
	assert_int(CampaignIntroScreen.chars_at(CampaignIntroScreen.TYPE_AT + 10.0, 40)).is_equal(40)
	assert_float(CampaignIntroScreen.wait_at(38)).is_equal_approx(CampaignIntroScreen.TYPE_AT + 1.0, 0.001)


func _screen(line: String = "Turn back now.") -> CampaignIntroScreen:
	var page: CampaignIntroScreen = auto_free(CampaignIntroScreen.new({"kind": "elite", "name": "Test Deck",
		"texture": CampaignIntro.CUTOUT_DIR + "tyde.webp", "line": line}))
	page.size = Vector2(1600, 1000)
	add_child(page)
	page.set_process(false)   # the test drives the clock
	return page


func test_the_intro_waits_for_the_player_once_the_line_is_complete() -> void:
	# Owner, 14 Dec 2026 (#9): "Pre-elite encounter screen should make you click to progress not auto progress to the duel".
	# Arrange
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	var n := page.line.get_total_character_count()
	var done_at := CampaignIntroScreen.typed_at(n)
	# Act / assert: the cutout enters, the bubble, then the typing.
	page.advance(0.5)
	assert_str(page.phase()).is_equal("enter")
	assert_float(page.cutout.modulate.a).is_greater(0.0)
	page.advance(CampaignIntroScreen.BUBBLE_AT + 0.1 - page.t)
	assert_str(page.phase()).is_equal("bubble")
	page.advance(CampaignIntroScreen.TYPE_AT + 0.2 - page.t)
	assert_str(page.phase()).is_equal("typing")
	assert_int(page.line.visible_characters).is_between(1, n - 1)
	assert_bool(page.skip.visible).is_true()
	assert_bool(page.fight.visible).is_false()
	# The line complete: the screen waits, Skip gives way to Fight.
	page.advance(done_at + 0.01 - page.t)
	assert_str(page.phase()).is_equal("waiting")
	assert_int(page.line.visible_characters).is_equal(n)
	assert_bool(page.fight.visible).is_true()
	assert_bool(page.skip.visible).is_false()
	# However long it is left: it never goes on by itself.
	page.advance(60.0)
	assert_array(ends).is_empty()
	assert_str(page.phase()).is_equal("waiting")
	assert_float(page.fight.modulate.a).is_equal(1.0)


func test_a_click_while_waiting_goes_on_to_the_fight() -> void:
	# Arrange: the line complete, the screen waiting.
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(CampaignIntroScreen.wait_at(page.line.get_total_character_count()) + 2.0)
	assert_str(page.phase()).is_equal("waiting")
	# Act: a left click anywhere on the screen.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(300, 300)
	page._gui_input(click)
	# Assert: on to the battle, once, not skipped.
	assert_array(ends).is_equal([false])
	assert_str(page.phase()).is_equal("done")
	page._gui_input(click)
	assert_array(ends).is_equal([false])


func test_enter_presses_the_fight_button_while_waiting() -> void:
	# Arrange
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(CampaignIntroScreen.wait_at(page.line.get_total_character_count()) + 1.0)
	# The Fight button is the screen's main button, where Skip was (bottom right).
	assert_object(EnterKey.primary_of(page)).is_same(page.fight)
	assert_str(page.fight.kind).is_equal("primary")
	var fr := page.fight.get_global_rect()
	assert_float(fr.end.x).is_equal_approx(page.skip.get_global_rect().end.x, 1.0)
	assert_float(fr.end.y).is_equal_approx(page.skip.get_global_rect().end.y, 1.0)
	# Act: Enter (ui_accept).
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	page._unhandled_key_input(ev)
	# Assert
	assert_array(ends).is_equal([false])


func test_the_fight_button_goes_on_and_escape_still_skips_while_waiting() -> void:
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(CampaignIntroScreen.wait_at(page.line.get_total_character_count()) + 1.0)
	page.fight.pressed.emit()
	assert_array(ends).is_equal([false])
	# A second screen: Esc while it waits is still Skip.
	var other := _screen()
	await await_idle_frame()
	var ends2 := []
	other.finished.connect(func(s: bool): ends2.append(s))
	other.advance(CampaignIntroScreen.wait_at(other.line.get_total_character_count()) + 1.0)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	other._unhandled_key_input(esc)
	assert_array(ends2).is_equal([true])


func test_a_click_that_completes_the_line_never_goes_on_at_once() -> void:
	# Arrange: mid-typing.
	var page := _screen("A rather long line that takes a while to type out in full.")
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(CampaignIntroScreen.TYPE_AT + 0.2)
	# Act: a double click (two accepts in the same moment).
	page.accept()
	page.accept()
	# Assert: the line whole, the screen waiting; the second press inside the guard did nothing.
	assert_str(page.phase()).is_equal("waiting")
	assert_array(ends).is_empty()
	page.advance(CampaignIntroScreen.GO_GUARD + 0.01)
	page.accept()
	assert_array(ends).is_equal([false])


func test_skip_goes_to_the_battle_at_once() -> void:
	# Arrange
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(0.3)
	# Act: the small Skip button (bottom right).
	page.skip.pressed.emit()
	# Assert
	assert_array(ends).is_equal([true])
	assert_str(page.phase()).is_equal("done")
	var r := page.skip.get_global_rect()
	assert_float(r.position.x).is_greater(1300.0)
	assert_float(r.position.y).is_greater(880.0)
	assert_float(r.size.x).is_less(200.0)


func test_escape_skips() -> void:
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	page._unhandled_key_input(ev)
	assert_array(ends).is_equal([true])


func test_a_click_completes_the_line_and_the_wait_starts_from_there() -> void:
	# Arrange: mid-typing.
	var page := _screen("A rather long line that takes a while to type out in full.")
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	page.advance(CampaignIntroScreen.TYPE_AT + 0.2)
	var n := page.line.get_total_character_count()
	assert_int(page.line.visible_characters).is_less(n)
	# Act
	page.complete_line()
	# Assert: the whole line now, and the screen waits (for good).
	assert_int(page.line.visible_characters).is_equal(n)
	assert_str(page.phase()).is_equal("waiting")
	assert_bool(page.fight.visible).is_true()
	page.advance(30.0)
	assert_array(ends).is_empty()


func test_reduce_motion_shows_the_line_whole_and_keeps_its_reading_time() -> void:
	# Arrange
	UIStyle.reduce_motion = true
	var page := _screen()
	await await_idle_frame()
	var ends := []
	page.finished.connect(func(s: bool): ends.append(s))
	var n := page.line.get_total_character_count()
	# Act / assert: no movement; the whole line at once.
	page.advance(CampaignIntroScreen.REDUCED_TYPE_AT + 0.01)
	assert_int(page.line.visible_characters).is_equal(n)
	assert_vector(page.cutout.scale).is_equal(Vector2.ONE)
	# The Fight button after the line's typing time; then it waits for the player.
	page.advance(CampaignIntroScreen.wait_at(n, true) - page.t - 0.05)
	assert_bool(page.fight.visible).is_false()
	page.advance(0.1)
	assert_str(page.phase()).is_equal("waiting")
	assert_bool(page.fight.visible).is_true()
	page.advance(30.0)
	assert_array(ends).is_empty()


func test_under_reduce_motion_a_click_brings_the_fight_button_at_once() -> void:
	UIStyle.reduce_motion = true
	var page := _screen("A rather long line that takes a while to read through in full.")
	await await_idle_frame()
	page.advance(CampaignIntroScreen.REDUCED_TYPE_AT + 0.01)
	assert_str(page.phase()).is_equal("typing")
	page.accept()
	assert_str(page.phase()).is_equal("waiting")
	assert_bool(page.fight.visible).is_true()
