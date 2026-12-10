extends GdUnitTestSuite
## Owner feedback of 9 Dec 2026 (screens/png/appendix.png): the appendix in the Gilt modal design; a click anywhere off
## it closes it, as the in-game menu, and so does Esc (batch 4: also the regular modal's round close button at its top
## right, and centred in the window rather than over the board); the Shield status (key "eternal")
## gets its own shield badge everywhere the old Eternal glyph showed; and Shield animates as a shield forming on the
## unit when applied and taking the hit (cracking, then fading or shattering) when it stops a destruction.

const BASTION := 93     # a plain Dragon unit (rules_status_sheet_2026_12_09_test)
const BADGE_SVG := "res://assets/icons/status/badge_eternal.svg"
const GLYPH_SVG := "res://assets/icons/status/eternal.svg"

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	UIStyle.reduce_motion = false
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = false


func _open() -> void:
	gs.appendix.button.pressed.emit()
	await await_idle_frame()
	assert_bool(gs.appendix.is_open()).is_true()


func _press(at: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	ev.global_position = at
	return ev


## The FxStatusArt looks playing on the screen's fx layers, as [key, mode].
func _looks() -> Array:
	var out := []
	for layer in [gs.fx_layer, gs.banner_layer]:
		if layer == null:
			continue
		for n in layer.find_children("*", "Control", true, false):
			if n is FxStatusArt and not (n as FxStatusArt).glow:
				out.append([(n as FxStatusArt).key, (n as FxStatusArt).mode])
	return out


# ------------------------------------------------------------ appendix

func test_appendix_has_one_round_close_button_at_its_top_right() -> void:
	await _open()
	await await_millis(500)   # the opening pop settled (global rects include its scale)
	# Batch 4 (owner, 9 Dec 2026): the regular modal's close button is back, the plate's only button besides the
	# sections' fold heads (owner, 10 Dec 2026 (b): the sections fold).
	var btns := gs.appendix.panel.find_children("*", "BaseButton", true, false).filter(func(b): return not b is GameAppendix.FoldHead)
	assert_array(btns).has_size(1)
	assert_bool(btns[0] is GiltRoundButton).is_true()
	assert_object(btns[0]).is_same(gs.appendix.close_button)
	var r := gs.appendix.panel.get_global_rect()
	var c := gs.appendix.close_button.get_global_rect()
	assert_float(c.end.x).is_equal_approx(r.position.x + GameAppendix.PAD_X + GameAppendix.content_w(), 1.0)
	# Design review M14: the in-game Settings' head (its top on the plate's top inset, the Cinzel title); round 2, N1:
	# title-only, no "IN GAME" kicker.
	assert_float(c.position.y).is_equal_approx(r.position.y + GameAppendix.PAD_TOP, 1.0)
	assert_object(gs.appendix.head.find_child("Eyebrow", true, false)).is_null()
	assert_str(gs.appendix.title.text).is_equal("Appendix")
	assert_float(gs.appendix.title.get_global_rect().position.y).is_equal_approx(r.position.y + GameAppendix.PAD_TOP, 1.0)


func test_a_click_outside_the_appendix_closes_it() -> void:
	await _open()
	assert_bool(gs.appendix.veil.visible).is_true()
	var r := gs.appendix.panel.get_global_rect()
	var outside := Vector2(r.position.x - 30.0, r.get_center().y)
	assert_bool(r.has_point(outside)).is_false()
	# The veil covers that point and takes input before the board and the top strip (GUI picks by tree order).
	var veil := gs.appendix.veil
	assert_bool(veil.get_global_rect().has_point(outside)).is_true()
	assert_int(veil.get_index()).is_greater(gs.menu.top_strip.get_index())
	assert_int(gs.appendix.panel.get_index()).is_greater(veil.get_index())
	# Act: the press lands on the veil (as GameMenu's outside-click tests drive its catcher)
	veil.gui_input.emit(_press(outside))
	await await_millis(300)
	assert_bool(gs.appendix.is_open()).is_false()
	assert_bool(gs.appendix.veil.visible).is_false()


func test_a_click_inside_the_appendix_keeps_it_open() -> void:
	await _open()
	# The plate stops the press (it never reaches the veil under it).
	assert_int(gs.appendix.panel.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	gs.appendix.panel.gui_input.emit(_press(gs.appendix.panel.get_global_rect().get_center()))
	await await_millis(100)
	assert_bool(gs.appendix.is_open()).is_true()


func test_esc_closes_the_appendix() -> void:
	await _open()
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	get_viewport().push_input(ev)
	await await_millis(300)
	assert_bool(gs.appendix.is_open()).is_false()


func test_appendix_is_centred_in_the_window_at_the_design_width() -> void:
	await _open()
	await await_millis(500)   # the opening pop settled (get_rect includes its scale)
	var p := gs.appendix.panel
	assert_float(p.size.x).is_equal(GameAppendix.W)
	assert_float(absf(p.position.x + p.size.x / 2.0 - gs.size.x / 2.0)).is_less_equal(1.0)
	assert_bool(p.position.y >= GameAppendix.EDGE - 1.0 and p.get_rect().end.y <= gs.size.y - GameAppendix.EDGE + 1.0).is_true()


func test_appendix_shows_the_sheet_text_and_names_for_every_status() -> void:
	await _open()
	for k in CardDB.STATUS_ORDER + ["rune"]:
		var card := gs.appendix.panel.find_child("Status_%s" % k, true, false)
		assert_object(card).override_failure_message(k).is_not_null()
		assert_str((card.find_child("Name", true, false) as Label).text).is_equal(CardDB.status_name(k))
		assert_str((card.find_child("Effect", true, false) as Label).text).is_equal(StatusHelp.describe(k))
		assert_str((card.find_child("Badge", true, false) as CardStatusIcons.Token).key).is_equal(k)
	assert_str((gs.appendix.panel.find_child("Status_eternal", true, false).find_child("Name", true, false) as Label).text).is_equal("Shield")


func test_type_wheels_follow_the_type_advantage_table() -> void:
	var cyc := GameAppendix.cycles()
	assert_array(cyc).is_equal([["Water", "Fire", "Earth", "Lightning"], ["Light", "Dark", "Physical"]])
	for c in cyc:
		for i in c.size():
			assert_str(String(CardDB.TYPE_ADVANTAGE[c[i]])).is_equal(String(c[(i + 1) % c.size()]))
	var wheels := gs.appendix.types.get_children()
	assert_int(wheels.size()).is_equal(2)
	assert_str((wheels[0] as GameAppendix.TypeWheel).title).is_equal("Elemental")
	assert_str((wheels[1] as GameAppendix.TypeWheel).title).is_equal("Special")


# ------------------------------------------------------------ the Shield badge

func test_the_shield_badge_is_the_texture_for_eternal() -> void:
	var tex := CardStatusIcons.badge("eternal")
	assert_object(tex).is_not_null()
	assert_str(tex.resource_path).is_equal(BADGE_SVG)
	var svg := FileAccess.get_file_as_string(BADGE_SVG)
	assert_str(svg).contains('Legion status badge "eternal" (buff)')
	# The shield glyph (tools/gen_status_badges.py SHIELD) is the badge's glyph and the plain glyph too; the ankh is gone.
	var glyph := FileAccess.get_file_as_string(GLYPH_SVG)
	assert_str(glyph).contains("Shield")
	var d := glyph.get_slice('d="', 1).get_slice('"', 0)
	assert_str(d).starts_with("M256 40.0")
	assert_str(svg).contains(d.substr(0, 40))
	assert_str(svg).not_contains("M79.625 22.03")   # the old ankh's path


func test_the_status_token_and_the_arrow_mark_draw_the_shield_badge() -> void:
	var tok := CardStatusIcons.Token.new("eternal", CardStatusIcons.kind_of("eternal"), 36.0)
	assert_int(tok.kind).is_equal(CardStatusIcons.KIND_BUFF)
	tok.free()
	assert_object(CardStatusIcons.texture("eternal")).is_not_null()
	assert_str(CardStatusIcons.texture("eternal").resource_path).is_equal(GLYPH_SVG)


# ------------------------------------------------------------ the Shield animation

func test_shield_stopping_a_destruction_sends_the_block_event_before_its_expiry() -> void:
	var tm := TB.make()
	var u := TB.unit(tm, 0, BASTION, 0)
	tm.apply_status(u, "eternal", 2)
	var at := tm.log_entries.size()
	TB.kill(tm, u, 1)
	var evs := []
	for i in range(at, tm.log_entries.size()):
		for e in tm.log_entries[i]["fx"]:
			if String(e.get("k", "")).begins_with("status"):
				evs.append(e)
	assert_int(evs.size()).is_equal(1)
	assert_str(String(evs[0]["by"])).is_equal("eternal")
	assert_int(int(evs[0]["left"])).is_equal(1)
	# The last stack: the block, then the Shield's expiry.
	at = tm.log_entries.size()
	TB.kill(tm, u, 1)
	evs = []
	for i in range(at, tm.log_entries.size()):
		for e in tm.log_entries[i]["fx"]:
			if String(e.get("k", "")).begins_with("status"):
				evs.append([String(e["k"]), String(e.get("by", e.get("s", ""))), int(e.get("left", -1))])
	assert_array(evs).is_equal([["status_blocked", "eternal", 0], ["status_expire", "eternal", -1]])
	assert_bool(tm.unit_on_field(u)).is_true()


func test_shield_apply_plays_the_shield_forming_look() -> void:
	gs.fx._status.apply({"p": 1, "zone": "unit", "slot": 0}, "eternal", 1)
	assert_array(_looks()).contains([["eternal", "apply"]])
	gs.fx.finish_all()


func test_shield_block_plays_the_shield_taking_the_hit() -> void:
	gs.fx._status.blocked({"p": 1, "zone": "unit", "slot": 1}, "destroy", "eternal", 1)
	assert_array(_looks()).contains([["eternal", "shield_block"]])
	gs.fx.finish_all()


func test_the_last_shield_stack_shatters_and_its_expiry_does_not_fade_it_again() -> void:
	var at := {"p": 1, "zone": "unit", "slot": 2}
	gs.fx._status.blocked(at, "destroy", "eternal", 0)
	assert_array(_looks()).contains([["eternal", "shield_break"]])
	gs.fx._status.expire(at, "eternal")
	assert_array(_looks()).not_contains([["eternal", "expire"]])
	assert_array(_looks()).contains([["eternal", "shield_break"]])
	gs.fx.finish_all()


func test_a_shield_block_in_a_batch_is_scheduled_with_its_sound() -> void:
	var tm := TB.make()
	var u := TB.unit(tm, 1, BASTION, 0)
	tm.apply_status(u, "eternal", 1)
	var since := int(tm.log_entries[-1]["seq"])
	TB.kill(tm, u, 0)
	var batch := []
	for row in MatchView.log_for(tm, 0, since):
		for f in row["fx"]:
			batch.append(f)
	gs.fx.play(batch, {})
	assert_int(gs.fx.last_plan.filter(func(s): return String(s["tag"]) == "status_blocked:eternal").size()).is_equal(1)
	assert_int(gs.fx.last_plan.filter(func(s): return String(s["tag"]).begins_with("sfx:status_blocked")).size()).is_equal(1)
	gs.fx.finish_all()


func test_reduce_motion_shows_the_shield_badge_without_the_animation() -> void:
	UIStyle.reduce_motion = true
	gs.fx._status.blocked({"p": 1, "zone": "unit", "slot": 3}, "destroy", "eternal", 0)
	gs.fx._status.apply({"p": 1, "zone": "unit", "slot": 4}, "eternal", 1)
	assert_array(_looks()).is_empty()
	gs.fx.finish_all()


func test_every_shield_look_draws_through_its_timeline() -> void:
	var holder: Control = auto_free(Control.new())
	add_child(holder)
	for mode in ["apply", "shield_block", "shield_break"]:
		for g in [false, true]:
			var art := FxStatusArt.new()
			art.key = "eternal"
			art.mode = mode
			art.glow = g
			art.size = Vector2(85, 128)
			holder.add_child(art)
			for tv in [0.0, 0.05, 0.2, 0.3, 0.45, 0.6, 0.8, 0.99, 1.0]:
				art.t = tv
				art.queue_redraw()
				await await_idle_frame()
	assert_int(holder.get_child_count()).is_equal(6)
	var outline := FxStatusArt.shield_outline(Vector2(50, 50), 60.0)
	assert_int(outline.size()).is_greater(20)
	assert_bool(Geometry2D.triangulate_polygon(outline).size() > 0).is_true()
