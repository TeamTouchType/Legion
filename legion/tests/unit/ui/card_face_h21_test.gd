extends GdUnitTestSuite
## 21 Oct owner batch, card face (design/owner-feedback-2026-10-21.md H10, H12, H14, H16, H17, H19,
## H20, H21), updated for the Gilt card (5 Dec 2026): no rules text on a front, selection brackets draw
## above the zones, card names stay whole on one line inside the banner, the category word is centred.

## Dante (#36): the longest unit rules text in the database.
const LONG_TEXT_ID := 36
## The left-pane subject card size (GamePromptBanner.SUBJECT_CARD).
const PANE := Vector2(64, 96)


func _widget(v: Dictionary, kind: String, sz: Vector2 = Vector2.ZERO, rotated: bool = false) -> CardWidget:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	w.auto_hover = false
	w.setup(v, kind, "", rotated)
	host.add_child(w)
	if sz != Vector2.ZERO:
		GameUi.resize_card(w, sz)
	return w


func _view(id: int, zone: String = "hand") -> Dictionary:
	var v := MatchView.summary_view(Series.card_summary(id))
	v["zone"] = zone
	return v


func _trace(w: CardWidget) -> Array:
	w.set_text_tracing(true)
	await get_tree().process_frame
	await get_tree().process_frame
	return w.text_trace()


# ---------------------------------------------------------------- no rules on a front

## Gilt card (owner, 5 Dec 2026): the front shows art, name and category only; the rules live on the
## flipped back and in the side panel, so no rules paragraph is ever drawn on a front.
func test_gilt_front_draws_no_rules_paragraph() -> void:
	for id in [LONG_TEXT_ID, 147, 45, 182, 185]:
		var w := _widget(_view(id), "mini", PANE)
		var paras := (await _trace(w)).filter(func(r): return r[0] == "para")
		assert_int(paras.size()).override_failure_message("card %d draws rules on its front" % id).is_equal(0)


# ---------------------------------------------------------------- H12 selection brackets

func test_selected_card_draws_above_later_zones_and_drops_back_when_cleared() -> void:
	var row: Control = auto_free(Control.new())
	add_child(row)
	var zone_a := CardWidget.new().setup(null, "board")
	var zone_b := CardWidget.new().setup(null, "board")
	row.add_child(zone_a)
	row.add_child(zone_b)
	var card := CardWidget.new().setup(_view(LONG_TEXT_ID, "unit"), "board")
	zone_a.add_child(card)
	card.set_marks(false, true)
	assert_int(card.z_index).is_greater(zone_b.z_index)
	assert_bool(card.z_as_relative).is_true()
	card.set_marks(false, false)
	assert_int(card.z_index).is_equal(0)


# ---------------------------------------------------------------- H14 / H19 one-line names

func test_long_names_show_whole_on_one_line_on_every_kind() -> void:
	# Anduras (#99), Drako (#185), Saviour Appears (#165), Infernogate (#58). Field tokens carry no name
	# (the Gilt compact face); every full face prints the whole name once, inside the banner.
	for id in [99, 185, 165, 58]:
		for kind in ["mini", "hand", "big"]:
			var v := _view(id, "hand")
			var nm := String(v["name"])
			var w := _widget(v, kind)
			var lines := (await _trace(w)).filter(func(r): return r[0] == "line" and r.size() > 7 and r[7] == "name")
			assert_int(lines.size()).override_failure_message("%s on %s: %d name lines" % [nm, kind, lines.size()]).is_equal(1)
			assert_str(String(lines[0][1])).is_equal(nm)
			var banner: Rect2 = lines[0][8]
			# CA2 (7 Dec 2026): the name may span NAME_MAX_W of the wider banner (6 Dec: 520 of 570).
			var share := GiltCardFace.NAME_MAX_W / GiltCardFace.NAME_BANNER.size.x
			assert_float(float(lines[0][4])).override_failure_message("%s overruns the banner on %s" % [nm, kind]).is_less_equal(banner.size.x * share + 0.5)


# ---------------------------------------------------------------- Gilt category line

func test_category_word_is_centred_under_the_name() -> void:
	# Shimmer Serum (Spell), Magic Cylinder (Trap), Mark of Desire (Power), a Unit.
	for id in [182, 45, 149, 1]:
		var v := _view(id)
		var w := _widget(v, "hand")
		var tr: Array = await _trace(w)
		var rows := tr.filter(func(r): return r[0] == "line" and r.size() > 7 and r[7] == "category")
		assert_int(rows.size()).is_equal(1)
		assert_str(String(rows[0][1])).is_equal(GiltCardFace.category_word(v))
		var mid := (rows[0][3] as Vector2).x + float(rows[0][4]) / 2.0
		assert_float(mid).is_equal_approx(w.size.x / 2.0, 1.0)


# ---------------------------------------------------------------- stats that vary

## The texts of the ATK and DEF badges of a widget's last draw.
func _stat_texts(trace: Array) -> Array:
	return trace.filter(func(r): return r[0] == "centred" and r.size() > 4 and r[4] in ["atk", "def"]).map(func(r): return r[1])


func test_a_stat_that_varies_reads_a_question_mark_on_the_face() -> void:
	# Shapeshifter Loak (#19) is printed ?/?: the face says so, as the Card details pane does, not 0/0.
	for kind in ["hand", "mini", "big", "board"]:
		var w := _widget(MatchView.def_view(19), kind)
		assert_array(_stat_texts(await _trace(w))).override_failure_message(kind).is_equal(["?", "?"])


func test_a_combat_preview_still_shows_its_number_on_a_stat_that_varies() -> void:
	var w := _widget(MatchView.def_view(19), "board")
	w.set_preview("atk", 12, 0)
	assert_array(_stat_texts(await _trace(w))).is_equal(["12", "?"])


func test_a_stat_of_zero_still_reads_zero() -> void:
	var v := _view(1)
	v["atk"] = 0
	assert_array(_stat_texts(await _trace(_widget(v, "hand")))).is_equal(["0", str(v["def"])])


# ---------------------------------------------------------------- the flip under reduced motion

func test_a_flip_under_reduced_motion_turns_at_once_without_an_empty_tween() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	var w := _widget(_view(LONG_TEXT_ID), "hand")
	w.flip_on_hover = true
	w._flip_to(true)
	var tw = w.get_meta(&"flip_tw") if w.has_meta(&"flip_tw") else null
	UIStyle.reduce_motion = was
	assert_float(w.flip_t).is_equal(1.0)
	assert_bool(tw is Tween and (tw as Tween).is_valid()).is_false()


func test_reduced_motion_stops_a_flip_under_way() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	var w := _widget(_view(LONG_TEXT_ID), "hand")
	w.flip_on_hover = true
	w._flip_to(true)
	await get_tree().process_frame
	UIStyle.reduce_motion = true
	w._flip_to(false)
	for i in 3:
		await get_tree().process_frame
	var at := w.flip_t
	UIStyle.reduce_motion = was
	assert_float(at).is_equal(0.0)


# ---------------------------------------------------------------- rounded outline

func test_rounded_window_outline_stays_inside_and_cuts_the_corner() -> void:
	var rect := Rect2(3, 3, 79, 79)
	var pts := CardGeometry.round_rect_pts(rect, 4.0)
	for p in pts:
		assert_bool(rect.grow(0.01).has_point(p)).is_true()
	assert_bool(pts.has(rect.position)).is_false()


# ---------------------------------------------------------------- overlay layer (performance)

func test_animated_selection_repaints_only_the_overlay_not_the_face() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	var w := _widget(_view(LONG_TEXT_ID, "unit"), "board")
	w.set_marks(true, true)
	w.set_ready(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var before := w.face_draws
	for i in 4:
		await get_tree().process_frame
	UIStyle.reduce_motion = was
	assert_bool(w.is_processing()).is_true()
	assert_int(w.face_draws).is_equal(before)


func test_overlay_layer_is_internal_and_takes_the_dim() -> void:
	var w := _widget(_view(LONG_TEXT_ID, "unit"), "board")
	assert_int(w.get_child_count()).is_equal(0)
	w.set_marks(false, false, true)
	var ov := w.get_child(0, true) as CanvasItem
	assert_object(ov.self_modulate).is_equal(w.self_modulate)


func test_selected_card_stays_under_the_fx_vignette() -> void:
	assert_int(CardWidget.SELECTED_Z).is_less(FxPlayer.VIGNETTE_Z)
