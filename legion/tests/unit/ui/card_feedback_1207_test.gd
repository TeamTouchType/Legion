extends GdUnitTestSuite
## The card items of the owner feedback of 7 Dec 2026 (design/ui-feedback-2026-12-07.md): CA1-CA3 (name and
## spacing of the front and the rules back), F1 (bolder "can act" glow), F9 (larger icons), G3 (greyed cost gem
## when a card cannot be paid for), G9 (Fusion purple, Arcane blue), O10 (statuses clear of the name), O13 (a
## face-down Trap names itself to its owner), O20 (Arcane's stone rune gem) and O22 (the grey race pennant).

## E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (240 x 339.3 and 152.8 x 216 before).
const BIG := Vector2(240, 360)
const HAND := Vector2(152.8, 229.2)


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return -1


func _view(name: String, extra: Dictionary = {}) -> Dictionary:
	var v := MatchView.def_view(_find(name))
	for k in extra:
		v[k] = extra[k]
	return v


func _widget(v: Dictionary, kind: String) -> CardWidget:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.auto_hover = false
	w.setup(v, kind)
	return w


func _traced(w: CardWidget) -> Array:
	w.set_text_tracing(true)
	await get_tree().process_frame
	await get_tree().process_frame
	return w.text_trace()


func _image(t: Texture2D) -> Image:
	var img := t.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Mean colour of the opaque pixels of `img`, weighted by alpha (every `step`-th pixel).
func _mean(img: Image, step: int = 3) -> Color:
	var acc := Vector3.ZERO
	var n := 0.0
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			var c := img.get_pixel(x, y)
			if c.a > 0.3:
				acc += Vector3(c.r, c.g, c.b) * c.a
				n += c.a
	acc /= maxf(n, 0.001)
	return Color(acc.x, acc.y, acc.z)


# ---------------------------------------------------------------- CA2: the front's name

func test_front_name_banner_sits_higher_and_spans_almost_the_full_width() -> void:
	var b := GiltCardFace.NAME_BANNER
	# E2 (owner, 7 Dec 2026, 2:3): the foot's parts all sit FOOT_DY lower than on the 1080 master.
	assert_float(b.position.y).is_less(796.0 + GiltCardFace.FOOT_DY)   # the design's banner top
	assert_float(b.size.x).is_greater(GiltCardFace.W * 0.88)
	assert_float(b.end.y).is_less(GiltCardFace.CATEGORY_Y - 6.0)       # the category line stays under it
	assert_float(GiltCardFace.NAME_MAX_W).is_greater(520.0)   # the 6 Dec name width


func test_long_front_name_fills_the_width_on_one_line() -> void:
	var v := _view("Anduras, Fisherman of the Ocean Tribe")
	var w := _widget(v, "big")
	var trace := await _traced(w)
	var rows := trace.filter(func(r): return r[0] == "line" and r.size() > 7 and String(r[7]) == "name")
	assert_int(rows.size()).is_equal(1)
	var m := w.card_rect().size.x / GiltCardFace.W
	var drawn_w := float(rows[0][4])
	assert_float(drawn_w).is_less_equal(GiltCardFace.NAME_MAX_W * m + 0.5)
	assert_float(drawn_w).is_greater(GiltCardFace.NAME_MAX_W * m * 0.9)   # it uses the width
	assert_int(int(rows[0][2])).is_greater_equal(roundi(GiltCardFace.NAME_MIN_PX * m) - 1)


# ---------------------------------------------------------------- CA1 / CA3: the rules back

func test_rules_back_name_and_race_line_are_one_line_each() -> void:
	for n in ["Anduras, Fisherman of the Ocean Tribe", "Tiger Mage, Councillor of The Order", "Noble Arthur", "Akiramari"]:
		var v := _view(n)
		for ps in [HAND, BIG]:
			var plan := GiltCardFace.back_plan(v, ps)
			var box: Rect2 = plan["rect"]
			var items: Array = plan["lay"]["items"]
			assert_str(String(items[0]["kind"])).is_equal("name")
			assert_str(String(items[1]["kind"])).is_equal("sub")
			for it in [items[0], items[1]]:
				var f: Font = it["font"]
				var tw := f.get_string_size(String(it["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(it["fs"])).x * float(it["xk"])
				assert_float(tw).override_failure_message("%s %s too wide" % [n, it["kind"]]).is_less_equal(box.size.x * GiltCardFace.BACK_HEAD_W + 0.5)
				# one line: the item is one font line tall
				assert_float(float(it["h"])).is_less_equal(f.get_height(int(it["fs"])) + 0.01)


func test_rules_back_header_always_sits_at_the_top() -> void:
	assert_float(GiltCardFace.BACK_SLACK_TOP).is_equal(0.0)
	# A short text (lots of room) and a long one: the name is drawn on the first line of the box.
	for n in ["Basic Warrior", "Akiramari"]:
		var v := _view(n)
		var w := _widget(v, "big")
		w.flip_t = 1.0
		var trace := await _traced(w)
		var plan := GiltCardFace.back_plan(v, w.card_rect().size)
		var box: Rect2 = plan["rect"]
		var name_h := float(plan["lay"]["items"][0]["h"])
		var rows := trace.filter(func(r): return r[0] == "line" and String(r[1]) == String(v["name"]))
		assert_int(rows.size()).override_failure_message(n).is_equal(1)
		var base_y := (rows[0][3] as Vector2).y
		assert_float(base_y).override_failure_message(n).is_between(box.position.y, box.position.y + name_h + 0.5)


func test_rules_back_spacing_is_tighter() -> void:
	# Smaller margins than the 6 Dec box (74, 82, 616 wide).
	var b: Array = GiltCardFace.BACK_BOXES[0]
	assert_float(float(b[0])).is_less(74.0)
	assert_float(float(b[1])).is_less(82.0)
	assert_float(float(b[2])).is_greater(616.0)
	var v := _view("Akiramari")
	var lay := GiltCardFace._layout_at(v, GiltRulesBlock.sections_of(v), 600.0, 1.0, 1.0)
	var items: Array = lay["items"]
	# The race line close under the name (6 Dec: 26 x 0.6), a trigger right on its text. Owner, 10 Dec 2026 (ribbon
	# headers): the title now sits on a ribbon that pads it, so the ribbon keeps a small gap (CardRulesBack.RIB_GAP)
	# to its text, still well under the gap between sections.
	assert_float(float(items[0]["gap"])).is_less(26.0 * 0.6)
	for it in items:
		if String(it["kind"]) == "head":
			assert_float(float(it["gap"])).is_less_equal(CardRulesBack.RIB_GAP)
			assert_float(float(it["gap"])).is_less(CardRulesBack.SEC_GAP / 2.0)
	# Long texts get more of the card: Akiramari's text is set larger than in the 6 Dec box at hand size.
	var old_box := Vector2(616.0, GiltCardFace.H - 82.0 - 90.0) * (HAND.x / GiltCardFace.W)
	var plan := GiltCardFace.back_plan(v, HAND)
	# The new box sets the text at least as large as the old box could (the keywords' bold, 7 Dec 2026, widened
	# the text, so at hand size both now reach the same 1% step of the scale search).
	var old_k := float(GiltCardFace._back_layout(v, old_box.x, old_box.y, HAND.x / GiltCardFace.W)["k"])
	assert_float(float(plan["lay"]["k"])).is_greater_equal(old_k)


# ---------------------------------------------------------------- F1 / F9

func test_ready_glow_is_bolder_and_wider_than_the_hover_halo() -> void:
	for sz in [CardWidget.SIZES["board"], HAND, BIG]:
		var r := Rect2(Vector2.ZERO, sz)
		assert_float(CardOverlays.ready_line(r)).is_greater_equal(CardOverlays.halo_line(r) * 1.5)
		assert_float(CardOverlays.ready_extent(r)).is_greater_equal(CardOverlays.halo_extent(r) * 1.6)
	assert_float(CardOverlays.READY_SOFT).is_greater(CardOverlays.HALO_SOFT)


func test_ready_glow_pushes_the_hover_halo_outside_it() -> void:
	# A card that can act and is hovered: the gold halo starts outside the bolder blue line.
	var w := _widget(_view("Basic Warrior"), "hand")
	w.set_ready(true)
	w.hovered = true
	await get_tree().process_frame
	assert_bool(w.is_ready_on()).is_true()
	assert_float(CardOverlays.ready_line(w.card_rect())).is_greater(CardOverlays.halo_line(w.card_rect()))


func test_cost_type_atk_and_def_icons_are_larger() -> void:
	assert_float(GiltCardFace.ICON_K).is_between(1.05, 1.2)
	assert_float(GiltCardFace.gem_rect_m(1.0).size.x).is_greater(112.0)
	assert_float(GiltCardFace.ring_rect_m(1.0).size.x).is_greater(106.0)
	assert_float(GiltCardFace.atk_rect_m(1.0).size.y).is_greater(163.0)
	assert_float(GiltCardFace.def_rect_m(1.0).size.y).is_greater(140.0)
	# Corners kept: every icon still inside the face, the badges clear of each other on a field token.
	for k in [1.0, GiltCardFace.COMPACT_K]:
		var face := Rect2(0, 0, GiltCardFace.W, GiltCardFace.H)
		for r in [GiltCardFace.gem_rect_m(k), GiltCardFace.ring_rect_m(k), GiltCardFace.atk_rect_m(k), GiltCardFace.def_rect_m(k)]:
			assert_bool(face.encloses(r)).is_true()
		assert_float(GiltCardFace.atk_rect_m(k).end.x).is_less(GiltCardFace.def_rect_m(k).position.x)
		assert_float(GiltCardFace.gem_rect_m(k).end.x).is_less(GiltCardFace.ring_rect_m(k).position.x)
	# The field token's name banner sits above its (larger) badges.
	assert_float(GiltCardFace.COMPACT_BANNER.end.y).is_less_equal(GiltCardFace.atk_rect_m(GiltCardFace.COMPACT_K).position.y + 1.0)


func test_category_word_is_larger_and_its_lines_stay_clear_of_it() -> void:
	# Owner (7 Dec 2026): the category word under the name a bit bigger (27 -> 32 face px).
	assert_float(GiltCardFace.CATEGORY_PX).is_equal(32.0)
	for word in ["UNIT", "FUSION", "ARCANE", "SPIRIT", "SPELL", "TRAP", "POWER"]:
		var visible_half := (GiltCardFace.category_word_width(word) - 8.0) / 2.0
		var gap := GiltCardFace.category_half_gap(word)
		assert_float(gap - visible_half).is_greater_equal(GiltCardFace.CATEGORY_GAP - 0.01)
		assert_float(381.0 - gap - 171.0).is_greater(100.0)   # each line keeps most of its length
	var w := _widget(_view("Chaos Witch"), "hand")
	w.size = BIG
	var lines: Array = await _traced(w)
	var cat: Array = lines.filter(func(l): return l[0] == "line" and l[1] == "UNIT" and String(l[l.size() - 1]) == "category")
	assert_int(cat.size()).is_equal(1)
	var m := BIG.x / GiltCardFace.W
	assert_int(int(cat[0][2])).is_equal(maxi(5, roundi(maxf(GiltCardFace.CATEGORY_MIN_PX, 32.0 * m))))


# ---------------------------------------------------------------- G3

func test_cannot_pay_compares_the_ap_cost_only() -> void:
	var three := _view("Solomon, the Tyrannical")
	assert_bool(CardWidget.cannot_pay(three, 2)).is_true()
	assert_bool(CardWidget.cannot_pay(three, 3)).is_false()
	var free := {"cost_kind": "ap", "cost": 0, "name": "x"}
	assert_bool(CardWidget.cannot_pay(free, 0)).is_false()   # G2: a 0-cost card is always payable
	assert_bool(CardWidget.cannot_pay(_view("Noble Arthur"), 0)).is_false()   # Arcane: paid with Runes, not AP
	assert_bool(CardWidget.cannot_pay(_view("Owlbear Druid"), 0)).is_false()  # Fusion
	assert_bool(CardWidget.cannot_pay({"hidden": true}, 0)).is_false()


func test_unaffordable_card_repaints_with_a_grey_cost_gem() -> void:
	var w := _widget(_view("Solomon, the Tyrannical"), "hand")
	await get_tree().process_frame
	var key := w.face_key()
	w.set_unaffordable(true)
	assert_bool(w.unaffordable).is_true()
	assert_int(w.face_key()).is_not_equal(key)
	var gold := Gilt.part("cost_gem")
	var grey := GiltCardFace.grey_texture(gold)
	assert_object(grey).is_not_same(gold)
	assert_object(GiltCardFace.grey_texture(gold)).is_same(grey)   # cached
	var cg := _mean(_image(grey))
	var cy := _mean(_image(gold))
	assert_float(cg.s).is_less(0.05)                     # grey, not gold
	# B25 (second list of 7 Dec): a lighter grey than the first (luminance x 0.5), still plainly duller than gold.
	assert_float(cg.v).is_less(cy.v * 0.9)
	assert_float(cg.v).is_greater(cy.v * 0.55)
	w.set_unaffordable(false)
	assert_int(w.face_key()).is_equal(key)


# ---------------------------------------------------------------- G9 / O20 / O22

func test_fusion_is_purple_and_arcane_blue_everywhere() -> void:
	var purple := func(c: Color) -> bool: return c.r > c.g and c.b > c.g and c.r > c.b * 0.6
	var blue := func(c: Color) -> bool: return c.b > c.r * 1.4 and c.b > c.g
	for c in [Gilt.category_color("fusion"), UIStyle.CATEGORY_COLORS["fusion"], UIStyle.COST_COLORS["fusion"], FxSummon.color_of("fusion")]:
		assert_bool(purple.call(c)).override_failure_message("fusion %s" % c.to_html()).is_true()
	for c in [Gilt.category_color("arcane"), UIStyle.CATEGORY_COLORS["arcane"], UIStyle.COST_COLORS["arcane"], FxSummon.color_of("arcane")]:
		assert_bool(blue.call(c)).override_failure_message("arcane %s" % c.to_html()).is_true()
	# The tinted card parts follow (regenerated by tools/card_parts/build_card_parts.py --retint).
	var fb := _mean(_image(Gilt.part_for("name_bg", "fusion")))
	var ab := _mean(_image(Gilt.part_for("name_bg", "arcane")))
	assert_float(fb.r).is_greater(ab.r)
	assert_float(ab.b - ab.r).is_greater(fb.b - fb.r)


func test_arcane_cost_is_the_stone_rune_with_a_blue_number() -> void:
	var v := _view("Noble Arthur")
	assert_str(GiltCardFace.gem_kind(v)).is_equal("arcane")
	assert_bool(GiltCardFace.cost_label(v).is_valid_int()).is_true()
	var ink := GiltCardFace.cost_ink(v)
	assert_bool(ink.b > ink.r and ink.b > ink.g).is_true()
	var w := _widget(v, "big")
	var trace := await _traced(w)
	var cost := trace.filter(func(r): return r[0] == "centred" and r.size() > 4 and String(r[4]) == "cost")
	assert_int(cost.size()).is_equal(1)
	assert_str(String(cost[0][1])).is_equal(GiltCardFace.cost_label(v))
	# The stone is grey (low saturation), not the gold hex.
	var stone := _mean(_image(Gilt.part("cost_gem_arcane")))
	assert_float(stone.s).is_less(0.35)


func test_race_pennant_is_grey() -> void:
	var p := _mean(_image(Gilt.part("pennant")))
	assert_float(p.s).is_less(0.3)    # was crimson (red, saturated)
	assert_bool(p.r < p.g * 1.4).is_true()


# ---------------------------------------------------------------- O10 / O13

## O10 regression: the status chips of a big face sat 774-866 (master) over the name banner (796-904); they now
## end above the banner top.
func test_status_chips_never_cover_the_front_name() -> void:
	var v := _view("Noble Arthur", {"zone": "unit", "statuses": {"retain": 1, "pierce": 1, "burn": 2, "poison": 3,
		"blind": 1, "curse": 1, "eternal": 1}, "runes": 2})
	for kind in ["big", "hand", "mini"]:
		var w := _widget(v, kind)
		await get_tree().process_frame
		await get_tree().process_frame
		var cr := w.card_rect()
		var m := cr.size.x / GiltCardFace.W
		var banner_top := cr.position.y + GiltCardFace.NAME_BANNER.position.y * m
		assert_int(w.status_hits().size()).is_equal(8)
		for h in w.status_hits():
			var r := (h["rect"] as Rect2).grow(-1.0)
			assert_float(r.end.y).override_failure_message("%s %s over the name" % [kind, h["label"]]).is_less_equal(banner_top + 0.5)


func test_face_down_trap_shows_its_name_to_its_owner() -> void:
	var v := _view("Dimensional Conversion", {"zone": "backrow", "face_up": false})
	var w := _widget(v, "trap")
	w.set_rotated(true)
	var trace := await _traced(w)
	var rows := trace.filter(func(r): return r[0] == "line" and r.size() > 7 and String(r[7]) == "set_name")
	assert_int(rows.size()).is_equal(1)
	assert_str(String(rows[0][1])).is_equal("Dimensional Conversion")
	# The name stays inside the card.
	assert_bool(w.card_rect().grow(0.5).encloses(rows[0][8])).is_true()
	# Hidden from the opponent: their view of the card has no name and draws the plain back.
	var o := _widget({"hidden": true, "zone": "backrow"}, "trap")
	o.set_rotated(true)
	var ot := await _traced(o)
	assert_array(ot.filter(func(r): return r.size() > 7 and String(r[7]) == "set_name")).is_empty()


func test_arcane_cost_number_has_no_outline() -> void:
	# Owner (7 Dec 2026): the blue Arcane number is drawn without its navy outline and glow.
	var consts := (load("res://src/ui/card/gilt_card_face.gd") as Script).get_script_constant_map()
	assert_bool(consts.has("ARCANE_EDGE")).is_false()
	# Owner, 9 Dec 2026: a changed cost's bright green / red is outlined on the gold gem, never on Arcane's stone.
	var arc := _view("Noble Arthur")
	arc["uid"] = 9
	arc["cost"] = int(arc.get("printed_cost", 1)) + 1
	assert_bool(GiltCardFace.cost_changed(arc)).is_true()
	assert_bool(GiltCardFace.cost_outlined(arc)).is_false()
	var ap := _view("Courageous Soldier", {"uid": 9})
	ap["cost"] = int(ap["printed_cost"]) + 1
	assert_bool(GiltCardFace.cost_outlined(ap)).is_true()
