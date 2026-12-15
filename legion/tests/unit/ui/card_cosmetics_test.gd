extends GdUnitTestSuite
## Card finishes and borders (P2, owner 10 Dec 2026; design/card-collection.md): the view keys map to the right
## look and shader parameters, a plain card is drawn exactly as before (no extra layers), reduce motion and
## thumbnails freeze the animation, and the layers follow the card (flip, dissolve FX, holographic tilt).

const UNIT := {"uid": 7, "id": 1, "name": "Test Knight", "category": "unit", "type": "Water", "cost": 2, "atk": 3,
	"def": 2, "printed_atk": 3, "printed_def": 2, "zone": "hand", "statuses": {},
	"art": {"image": "1.png", "card_img": "000.png", "type_icon": "Card/types/water.png"}}

var _rm := false


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm
	CardCosmetics.set_fixed_time(-1.0)


func _v(keys: Dictionary) -> Dictionary:
	var v := UNIT.duplicate(true)
	v.merge(keys, true)
	return v


func _card(v: Dictionary, kind: String = "hand") -> CardWidget:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(v.duplicate(true), kind)
	add_child(w)
	return w


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func _internal_names(w: CardWidget) -> Array:
	var out := []
	for i in w.get_child_count(true):
		out.append(String(w.get_child(i, true).name))
	return out


# ---------------------------------------------------------------- view keys -> look

func test_finish_keys_map_to_their_look() -> void:
	assert_str(CardCosmetics.finish_of(_v({"finish": "foil"}))).is_equal("foil")
	assert_str(CardCosmetics.finish_of(_v({"finish": "gilded"}))).is_equal("gilded")
	assert_str(CardCosmetics.finish_of(_v({"finish": "holo"}))).is_equal("holo")
	assert_str(CardCosmetics.finish_of(_v({"finish": "common"}))).is_equal("")
	assert_str(CardCosmetics.finish_of(_v({"finish": "sparkly"}))).is_equal("")
	assert_str(CardCosmetics.finish_of(UNIT)).is_equal("")


func test_alt_art_looks_like_its_rarity_whatever_finish_it_rolled() -> void:
	# P1's view key is "alt_art": true ("art" already holds the card's image paths).
	assert_str(CardCosmetics.finish_of(_v({"alt_art": true, "alt_rarity": "rare"}))).is_equal("foil")
	assert_str(CardCosmetics.finish_of(_v({"alt_art": true, "alt_rarity": "super", "finish": "foil"}))).is_equal("gilded")
	assert_str(CardCosmetics.finish_of(_v({"alt_art": true, "alt_rarity": "ultra"}))).is_equal("holo")


func test_the_art_image_paths_are_never_read_as_alt_art() -> void:
	assert_bool(CardCosmetics.is_alt_art(UNIT)).is_false()
	assert_bool(CardCosmetics.has_any(UNIT)).is_false()


func test_a_hidden_card_shows_no_finish_or_border() -> void:
	var v := {"hidden": true, "finish": "holo", "border": "gold"}
	assert_str(CardCosmetics.finish_of(v)).is_equal("")
	assert_str(CardCosmetics.border_of(v)).is_equal("")


func test_border_keys_and_the_elemental_wreath_per_type_or_category() -> void:
	assert_str(CardCosmetics.border_of(_v({"border": "bronze"}))).is_equal("bronze")
	assert_str(CardCosmetics.border_of(_v({"border": "elemental"}))).is_equal("elemental")
	assert_str(CardCosmetics.border_of(_v({"border": "standard"}))).is_equal("")
	assert_str(CardCosmetics.element_of(_v({"type": "Lightning"}))).is_equal("lightning")
	assert_str(CardCosmetics.element_of({"category": "spell", "type": ""})).is_equal("spell")
	assert_str(CardCosmetics.element_of({"category": "trap"})).is_equal("trap")
	assert_str(CardCosmetics.element_of({"category": "power"})).is_equal("power")
	assert_str(CardCosmetics.element_of({"category": "arcane", "type": ""})).is_equal(CardCosmetics.UNTYPED_ELEMENT)


func test_every_wreath_has_its_art_rect_and_motion() -> void:
	for e in CardCosmetics.ELEMENTS:
		assert_object(CardCosmetics.wreath_texture(e)).override_failure_message("wreath art " + e).is_not_null()
		assert_bool(CardCosmetics.WREATH_RECTS.has(e) and CardCosmetics.WREATH_FX.has(e)).is_true()
		var r := CardCosmetics.wreath_rect(e, Vector2(100, 150))
		# The wreath surrounds the card.
		assert_bool(r.encloses(Rect2(0, 0, 100, 150))).override_failure_message(e).is_true()


# ---------------------------------------------------------------- shader parameters

func test_finish_params_carry_the_mode_and_animate_at_card_size() -> void:
	var p := CardCosmetics.finish_params(_v({"finish": "gilded"}), 152.8)
	assert_int(int(p["mode"])).is_equal(2)
	assert_float(float(p["motion"])).is_equal(1.0)
	assert_float(float(p["detail"])).is_equal(1.0)
	assert_int(int(CardCosmetics.finish_params(_v({"finish": "foil"}), 152.8)["mode"])).is_equal(1)
	assert_int(int(CardCosmetics.finish_params(_v({"finish": "holo"}), 152.8)["mode"])).is_equal(3)
	assert_bool(CardCosmetics.finish_params(UNIT, 152.8).is_empty()).is_true()


func test_reduce_motion_freezes_every_effect() -> void:
	UIStyle.reduce_motion = true
	assert_float(float(CardCosmetics.finish_params(_v({"finish": "holo"}), 240.0)["motion"])).is_equal(0.0)
	assert_float(float(CardCosmetics.metal_params("gold", 240.0)["motion"])).is_equal(0.0)
	assert_float(float(CardCosmetics.elemental_params("fire", 240.0)["motion"])).is_equal(0.0)


func test_thumbnails_hold_still_and_drop_the_glints() -> void:
	var p := CardCosmetics.finish_params(_v({"finish": "foil"}), CardCosmetics.STILL_BELOW_PX - 1.0)
	assert_float(float(p["motion"])).is_equal(0.0)
	assert_float(float(p["detail"])).is_equal(0.0)
	assert_float(float(CardCosmetics.elemental_params("water", 40.0)["sparkle_amp"])).is_equal(0.0)


func test_elemental_params_place_the_card_inside_the_wreath() -> void:
	var p := CardCosmetics.elemental_params("water", 200.0)
	var c: Vector4 = p["card_uv"]
	assert_bool(c.x > 0.0 and c.y > 0.0 and c.x + c.z < 1.0 and c.y + c.w < 1.0).is_true()


# ---------------------------------------------------------------- geometry

func test_metal_frames_are_valid_triangle_lists_and_richer_by_tier() -> void:
	var counts := {}
	for metal in CardCosmetics.METALS:
		var m := CardCosmetics.metal_mesh(metal, Vector2(240, 360), 12.0)
		assert_int(m.idx.size() % 3).is_equal(0)
		assert_int(m.pts.size()).is_equal(m.cols.size())
		assert_int(m.pts.size()).is_equal(m.uvs.size())
		for i in m.idx:
			assert_bool(i >= 0 and i < m.pts.size()).is_true()
		counts[metal] = m.idx.size()
	# Gold adds jewels and crests over Silver's crest, Silver its inner line and crest over Bronze's rivets.
	assert_int(int(counts["gold"])).is_greater(int(counts["silver"]))


func test_the_metal_gradient_follows_the_design_stops() -> void:
	var stops: Array = CardCosmetics.METAL_STOPS["gold"]
	assert_bool(CardCosmetics.grad_at(stops, 0.0).is_equal_approx(Color("fff6d0"))).is_true()
	assert_bool(CardCosmetics.grad_at(stops, 0.65).is_equal_approx(Color("7a4e12"))).is_true()
	# CSS -144.7 deg runs from the top-right corner (0) to the bottom-left (1).
	assert_float(CardCosmetics.css_pos(Vector2(100, 0), Vector2(100, 150), CardCosmetics.RIM_DEG)).is_less(0.1)
	assert_float(CardCosmetics.css_pos(Vector2(0, 150), Vector2(100, 150), CardCosmetics.RIM_DEG)).is_greater(0.9)


# ---------------------------------------------------------------- the widget

func test_a_plain_card_makes_no_cosmetic_layers() -> void:
	# Default keys draw today's card through the same path: no extra canvas items, the art on the face.
	var w := _card(_v({"finish": "common", "border": "standard"}))
	await _settle()
	assert_object(w.cosmetic_layers()).is_null()
	assert_array(_internal_names(w)).is_equal(["Face", "Overlay"])


func test_a_finished_card_draws_its_art_under_the_face_with_the_finish_shader() -> void:
	var w := _card(_v({"finish": "holo", "border": "gold"}))
	await _settle()
	var cos := w.cosmetic_layers()
	assert_object(cos).is_not_null()
	assert_array(_internal_names(w)).is_equal([CardCosmeticLayers.UNDER_NAME, CardCosmeticLayers.ART_NAME, "Face",
		CardCosmeticLayers.DECO_NAME, "Overlay"])
	var fm := cos.art.material as ShaderMaterial
	assert_object(fm).is_not_null()
	assert_object(fm.shader).is_equal(CardCosmetics.FINISH_SHADER)
	assert_int(int(fm.get_shader_parameter("mode"))).is_equal(3)
	assert_object((cos.deco.material as ShaderMaterial).shader).is_equal(CardCosmetics.METAL_SHADER)
	assert_str(cos.finish).is_equal("holo")
	assert_str(cos.border).is_equal("gold")


func test_an_elemental_card_wears_the_elemental_shader() -> void:
	var w := _card(_v({"border": "elemental"}))
	await _settle()
	var cos := w.cosmetic_layers()
	assert_object((cos.deco.material as ShaderMaterial).shader).is_equal(CardCosmetics.ELEMENTAL_SHADER)
	assert_str(cos.element).is_equal("water")
	# No finish: the art stays on the face.
	assert_str(cos.finish).is_equal("")


func test_reduce_motion_freezes_a_shown_card_at_once() -> void:
	var w := _card(_v({"finish": "foil", "border": "silver"}))
	await _settle()
	var cos := w.cosmetic_layers()
	assert_float(float(cos.finish_mat.get_shader_parameter("motion"))).is_equal(1.0)
	# Act: the option is switched on while the card is shown (UIStyle.set_reduce_motion calls apply_motion).
	UIStyle.reduce_motion = true
	CardCosmetics.apply_motion()
	# Assert
	assert_float(float(cos.finish_mat.get_shader_parameter("motion"))).is_equal(0.0)
	assert_float(float(cos.deco_mat.get_shader_parameter("motion"))).is_equal(0.0)
	UIStyle.reduce_motion = false
	CardCosmetics.apply_motion()
	assert_float(float(cos.finish_mat.get_shader_parameter("motion"))).is_equal(1.0)


func test_a_thumbnail_card_holds_still_even_when_motion_is_allowed() -> void:
	var w := _card(_v({"finish": "holo"}), "back")
	w.setup(_v({"finish": "holo"}), "mini")
	w.custom_minimum_size = Vector2(40, 60)
	w.size = Vector2(40, 60)
	await _settle()
	var cos := w.cosmetic_layers()
	assert_float(float(cos.finish_mat.get_shader_parameter("motion"))).is_equal(0.0)
	CardCosmetics.apply_motion()
	assert_float(float(cos.finish_mat.get_shader_parameter("motion"))).is_equal(0.0)


func test_cosmetics_do_not_repaint_the_face_every_frame() -> void:
	var w := _card(_v({"finish": "holo", "border": "elemental"}))
	await _settle()
	var before := w.face_draws
	for i in 10:
		await get_tree().process_frame
	assert_int(w.face_draws).is_equal(before)


func test_the_rules_back_keeps_the_border_but_not_the_finish() -> void:
	var w := _card(_v({"finish": "gilded", "border": "bronze"}))
	w.flip_on_hover = true
	await _settle()
	w.flip_t = 1.0
	await _settle()
	var cos := w.cosmetic_layers()
	assert_str(cos.finish).is_equal("")
	assert_str(cos.border).is_equal("bronze")


func test_a_card_turned_face_down_drops_its_cosmetics() -> void:
	var w := _card(_v({"finish": "holo", "border": "gold"}))
	await _settle()
	w.setup({"hidden": true, "zone": "hand"}, "hand")
	await _settle()
	var cos := w.cosmetic_layers()
	assert_bool(cos.shown).is_false()
	assert_str(cos.finish).is_equal("")


func test_a_dissolving_card_burns_its_layers_with_it() -> void:
	var w := _card(_v({"finish": "holo", "border": "elemental"}))
	await _settle()
	var m := ShaderMaterial.new()
	m.shader = load(FxCardEffects.DISSOLVE_SHADER)
	w.material = m
	w.setup(_v({"finish": "holo", "border": "elemental", "atk": 4}), "hand")
	await _settle()
	var cos := w.cosmetic_layers()
	assert_bool(cos.art.use_parent_material).is_true()
	assert_bool(cos.deco.use_parent_material).is_true()


func test_the_holographic_finish_tilts_with_the_pointer() -> void:
	var w := _card(_v({"finish": "holo"}))
	await _settle()
	var cos := w.cosmetic_layers()
	var r := w.card_rect()
	cos.set_pointer(r.position, r)
	assert_bool((cos.finish_mat.get_shader_parameter("tilt") as Vector2).is_equal_approx(Vector2(-1, -1))).is_true()
	cos.set_pointer(Vector2.INF, r)
	assert_bool((cos.finish_mat.get_shader_parameter("tilt") as Vector2).is_zero_approx()).is_true()


func test_the_dim_reaches_the_layers() -> void:
	var w := _card(_v({"finish": "foil", "border": "gold"}))
	await _settle()
	w.set_marks(false, false, true)
	var cos := w.cosmetic_layers()
	assert_bool(cos.art.self_modulate.is_equal_approx(w.self_modulate)).is_true()
	assert_bool(cos.deco.self_modulate.is_equal_approx(w.self_modulate)).is_true()


func _strip(v: Dictionary) -> Control:
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.art_crop = true
	add_child(p)
	p.show_card(v)
	for c in p.get_children():
		if c is CardDetailsPanel.GiltArt:
			return c
	return null


func test_the_details_pane_art_strip_wears_the_finish() -> void:
	# Arrange / Act: a real card id so the art texture loads.
	var strip := _strip(_v({"id": 72, "finish": "gilded"}))
	# Assert
	assert_object(strip).is_not_null()
	var m := strip.material as ShaderMaterial
	assert_object(m).is_not_null()
	assert_int(int(m.get_shader_parameter("mode"))).is_equal(2)


func test_the_details_pane_art_strip_of_a_plain_card_is_untouched() -> void:
	var strip := _strip(_v({"id": 72}))
	assert_object(strip).is_not_null()
	assert_object(strip.material).is_null()


# ---------------------------------------------------------------- owner, 14 Dec 2026, #5: Foil and Gilded more obvious

func _shader_declares(uniform: String) -> bool:
	var code := (CardCosmetics.FINISH_SHADER as Shader).code
	return RegEx.create_from_string("uniform\\s+float\\s+" + uniform + "\\b").search(code) != null


func test_foil_sheen_is_brighter_and_wider_than_before() -> void:
	# Arrange: the first cut's sheen peaked at 0.41 (0.33 x 1.25, screen) over a band about 0.12 wide.
	var p := CardCosmetics.finish_params(_v({"finish": "foil"}), 152.8)
	# Assert: the shader takes both knobs, and Foil's are clearly stronger and wider
	assert_bool(_shader_declares("sheen_strength")).is_true()
	assert_bool(_shader_declares("sheen_width")).is_true()
	assert_float(float(p["sheen_strength"])).is_greater_equal(0.6)
	assert_float(float(p["sheen_width"])).is_greater_equal(0.15)


func test_gilded_has_a_stronger_gold_wash_and_a_gilt_edge() -> void:
	# Arrange: the first cut's wash floor was 0.18 and it had no edge.
	var p := CardCosmetics.finish_params(_v({"finish": "gilded"}), 152.8)
	# Assert
	assert_bool(_shader_declares("gold_wash")).is_true()
	assert_bool(_shader_declares("gold_edge")).is_true()
	assert_float(float(p["gold_wash"])).is_greater(0.18)
	assert_float(float(p["gold_edge"])).is_greater_equal(0.5)


func test_finish_strengths_stay_with_their_own_finish() -> void:
	# Holographic is untouched; Foil carries no gold, Gilded no sheen (distinct looks).
	var holo := CardCosmetics.finish_params(_v({"finish": "holo"}), 152.8)
	var foil := CardCosmetics.finish_params(_v({"finish": "foil"}), 152.8)
	var gild := CardCosmetics.finish_params(_v({"finish": "gilded"}), 152.8)
	for k in ["sheen_strength", "sheen_width", "gold_wash", "gold_edge"]:
		assert_bool(holo.has(k)).override_failure_message("holo " + k).is_false()
	assert_bool(foil.has("gold_edge")).is_false()
	assert_bool(gild.has("sheen_strength")).is_false()


func test_stronger_finishes_still_freeze_under_reduce_motion() -> void:
	UIStyle.reduce_motion = true
	for f in ["foil", "gilded"]:
		var p := CardCosmetics.finish_params(_v({"finish": f}), 240.0)
		assert_float(float(p["motion"])).override_failure_message(f).is_equal(0.0)
		assert_float(float(p["still_time"])).is_equal(float(CardCosmetics.STILL_TIMES[f]))
