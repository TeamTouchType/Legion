extends GdUnitTestSuite
## Owner's in-match notes of 9 Dec 2026:
##   1 the game-1 coin flip is centred on the screen, not the field
##   2 a normal hand overlaps only very slightly (the DEF shield shows); a hand too big to fit is squeezed
##   3 the plate names shrink to fit their box, no ellipsis
##   4 the Base ATK / DEF line shows only on a changed stat, a little bigger (details pane and Card Details modal)
##   5 a changed cost reads in the bright green / red of a changed ATK / DEF
##   6 the Card Details modal shows "ID: n" small at its bottom left
##   7 the Card Details modal's category tag carries the category icon

const BASIC_WARRIOR := 3
const COURAGEOUS := 20          # a unit (category "unit")
const PREMONITION := 235        # a Spell
## The resting card width and the most the resting cards may overlap (px): the DEF shield sits ~15 px in from the
## card's right edge, and a 2 degree turn between neighbours adds ~3 px at the foot.
const CARD_W := 110.0
const MAX_OVERLAP := 8.0
## The room a 1600 x 1000 window gives the hand (plates to sidebar), roughly.
const ROOM := 900.0


func _live_unit(id: int, atk: int, def: int) -> Dictionary:
	var v := MatchView.def_view(id)
	v["uid"] = 7   # a live instance of a game
	v["zone"] = "unit"
	v["printed_atk"] = int(CardDB.get_def(id)["atk"])
	v["printed_def"] = int(CardDB.get_def(id)["def"])
	v["atk"] = atk
	v["def"] = def
	return v


func _pane(v: Dictionary) -> CardDetailsPanel:
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.show_card(v)
	return p


func _base_lines(root: Node) -> Array:
	return root.find_children("Base", "Label", true, false)


func _host() -> Control:
	var h: Control = auto_free(Control.new())
	h.size = Vector2(1600, 1000)
	add_child(h)
	return h


# ------------------------------------------------------------------ 1 coin flip

func test_coin_flip_is_centred_on_the_screen_not_the_field() -> void:
	# Arrange: a game screen filling the window, its play field the upper left part.
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await await_idle_frame()
	gs.play_area = Rect2(0, 0, 1244, 827)
	var coin: CoinFlip = CoinFlip.new()
	gs._coin = coin
	gs.add_child(coin)
	# Act
	gs._place_coin()
	# Assert: the coin's area is the whole screen (its centre the window's centre), not the field.
	assert_bool(coin.coin_area().is_equal_approx(Rect2(Vector2.ZERO, gs.size))).is_true()
	assert_bool(coin.coin_area().get_center().is_equal_approx(gs.play_area.get_center())).is_false()
	coin.free()


# ------------------------------------------------------------------ 2 hand spread

func test_normal_hand_overlaps_only_slightly() -> void:
	for n in [2, 5, 6, 7]:
		# Act
		var step := GameHandView.rest_step(n, ROOM, CARD_W)
		# Assert: the cards still touch (a hand, not a row) but cover at most MAX_OVERLAP of each other.
		var overlap := CARD_W - step
		assert_float(overlap).override_failure_message("%d cards overlap %.1f px" % [n, overlap]).is_greater(0.0)
		assert_float(overlap).override_failure_message("%d cards overlap %.1f px" % [n, overlap]).is_less_equal(MAX_OVERLAP)


func test_hand_too_big_to_fit_is_squeezed_into_the_room() -> void:
	# Act: twelve cards in the same room.
	var step := GameHandView.rest_step(12, ROOM, CARD_W)
	# Assert: squeezed below the normal spacing, the whole hand inside the room, never under the floor.
	assert_float(step).is_less(FieldGeo.HAND_SPREAD)
	assert_float(step * 11.0 + CARD_W).is_less_equal(ROOM + 0.01)
	assert_float(GameHandView.rest_step(40, ROOM, CARD_W)).is_equal(FieldGeo.HAND_SPREAD_MIN)


# ------------------------------------------------------------------ 3 plate names

func _plate(name_s: String) -> PlayerPlate:
	var pl: PlayerPlate = auto_free(PlayerPlate.new())
	_host().add_child(pl)
	pl.update_from({"name": name_s, "hp": 60, "ap": 2}, false, true, "", "")
	return pl


func test_long_plate_name_shrinks_to_fit_without_an_ellipsis() -> void:
	# Arrange / act
	var pl := _plate("Bartholomew Wolfenstein")
	await await_idle_frame()
	await await_idle_frame()
	var l := pl.name_label
	var px := l.get_theme_font_size("font_size")
	# Assert: no ellipsis, the full name shown, smaller than the normal size and inside the label.
	assert_int(l.text_overrun_behavior).is_equal(TextServer.OVERRUN_NO_TRIMMING)
	assert_str(l.text).is_equal("BARTHOLOMEW WOLFENSTEIN")
	assert_int(px).is_less(PlayerPlate.NAME_PX)
	assert_float(PlayerPlate.name_width(l.text, px)).is_less_equal(l.size.x)
	# The measure is the label's own: the same text in the same font, unclipped, is no wider.
	var probe: Label = auto_free(Label.new())
	probe.text = l.text
	probe.add_theme_font_override("font", l.get_theme_font("font"))
	probe.add_theme_font_size_override("font_size", px)
	_host().add_child(probe)
	await await_idle_frame()
	assert_float(probe.get_minimum_size().x).is_less_equal(l.size.x + 1.0)


func test_short_plate_name_keeps_its_full_size() -> void:
	var pl := _plate("Bot")
	await await_idle_frame()
	await await_idle_frame()
	assert_int(pl.name_label.get_theme_font_size("font_size")).is_equal(PlayerPlate.NAME_PX)


func test_plate_plate_height_does_not_change_with_a_long_name() -> void:
	var a := _plate("Bot")
	var b := _plate("Bartholomew Wolfenstein")
	await await_idle_frame()
	await await_idle_frame()
	assert_float(b.size.y).is_equal_approx(a.size.y, 0.5)


# ------------------------------------------------------------------ 4 base ATK / DEF

func test_details_pane_hides_the_base_line_on_unchanged_stats() -> void:
	# Arrange / act: the Warrior at its printed 8 / 8.
	var d := CardDB.get_def(BASIC_WARRIOR)
	var p := _pane(_live_unit(BASIC_WARRIOR, int(d["atk"]), int(d["def"])))
	# Assert: neither ATK nor DEF says "Base".
	assert_int(_base_lines(p).size()).is_equal(0)


func test_details_pane_shows_the_base_line_only_on_the_changed_stat() -> void:
	# Arrange / act: ATK raised by 4, DEF unchanged.
	var d := CardDB.get_def(BASIC_WARRIOR)
	var p := _pane(_live_unit(BASIC_WARRIOR, int(d["atk"]) + 4, int(d["def"])))
	# Assert: one Base line, the ATK's, at the bigger size.
	var lines := _base_lines(p)
	assert_int(lines.size()).is_equal(1)
	assert_str((lines[0] as Label).text).is_equal("Base %d" % int(d["atk"]))
	assert_int((lines[0] as Label).get_theme_font_size("font_size")).is_equal(CardDetailsPanel.GILT_BASE_PX)
	assert_int(CardDetailsPanel.GILT_BASE_PX).is_greater(10)   # 10 before the 9 Dec notes


func test_details_pane_shows_a_lowered_def_base_line() -> void:
	var d := CardDB.get_def(BASIC_WARRIOR)
	var lines := _base_lines(_pane(_live_unit(BASIC_WARRIOR, int(d["atk"]), int(d["def"]) - 2)))
	assert_int(lines.size()).is_equal(1)
	assert_str((lines[0] as Label).text).is_equal("Base %d" % int(d["def"]))


func test_card_details_modal_base_line_follows_the_same_rule_and_is_bigger() -> void:
	var d := CardDB.get_def(BASIC_WARRIOR)
	var info: CardInfo = auto_free(CardInfo.new())
	info.show_card(_live_unit(BASIC_WARRIOR, int(d["atk"]), int(d["def"]) + 3))
	var boxes := info.find_children("*", "CardStatBox", true, false)
	assert_bool((boxes[0] as CardStatBox).show_base).is_false()
	assert_bool((boxes[1] as CardStatBox).show_base).is_true()
	assert_str((boxes[1] as CardStatBox).note_text()).is_equal("Base %d" % int(d["def"]))
	assert_int(CardStatBox.NOTE_PX).is_greater(12)   # 12 before the 9 Dec notes


# ------------------------------------------------------------------ 5 changed costs

func _hand_card(id: int, cost: int) -> Dictionary:
	var v := MatchView.def_view(id)
	v["uid"] = 9
	v["zone"] = "hand"
	v["cost"] = cost
	v["printed_cost"] = int(CardDB.get_def(id)["cost"])
	return v


## 10 Dec 2026 (owner: "a more obvious red/green"): a changed cost has its own saturated green / red (was the stat pair).
func test_changed_cost_uses_the_saturated_cost_green_and_red() -> void:
	var printed := int(CardDB.get_def(COURAGEOUS)["cost"])
	assert_object(GiltCardFace.cost_ink(_hand_card(COURAGEOUS, printed - 1))).is_equal(GiltCardFace.COST_UP_INK)
	assert_object(GiltCardFace.cost_ink(_hand_card(COURAGEOUS, printed + 1))).is_equal(GiltCardFace.COST_DOWN_INK)
	assert_object(GiltCardFace.cost_ink(_hand_card(COURAGEOUS, printed))).is_equal(GiltCardFace.COST_INK)
	assert_bool(GiltCardFace.cost_changed(_hand_card(COURAGEOUS, printed + 1))).is_true()
	assert_bool(GiltCardFace.cost_changed(_hand_card(COURAGEOUS, printed))).is_false()


func test_changed_cost_colours_are_the_raised_and_lowered_stat_colours() -> void:
	# The very colours of a raised / lowered ATK on the card (stat_value), bright (not the old deep green / red).
	var pt := CardPainter.new(null)
	pt.view = _live_unit(BASIC_WARRIOR, 99, 1)
	assert_object(GiltCardFace.stat_value(pt, true)[1]).is_equal(GiltCardFace.STAT_UP)
	assert_object(GiltCardFace.stat_value(pt, false)[1]).is_equal(GiltCardFace.STAT_DOWN)
	assert_float(GiltCardFace.STAT_UP.v).is_greater(0.8)
	assert_float(GiltCardFace.STAT_DOWN.v).is_greater(0.8)


func test_pane_cost_box_reads_a_changed_cost_on_an_outline() -> void:
	var printed := int(CardDB.get_def(COURAGEOUS)["cost"])
	var v := _hand_card(COURAGEOUS, printed + 1)
	v["zone"] = "unit"
	v["atk"] = v.get("printed_atk", v.get("atk"))
	var val := _pane(v).find_child("CostBox", true, false).find_child("Value", true, false) as Label
	assert_object(val.get_theme_color("font_color")).is_equal(GiltCardFace.COST_DOWN_INK)
	assert_int(val.get_theme_constant("outline_size")).is_greater(0)


# ------------------------------------------------------------------ 6 / 7 Card Details modal

func test_card_details_modal_shows_the_card_id_at_the_bottom_left() -> void:
	# Arrange / act
	var ins := CardInspector.open(_host(), _live_unit(COURAGEOUS, 10, 20))
	await await_idle_frame()
	await await_idle_frame()
	# Assert: "ID: 20", visible, at ID_PX, in the panel's bottom left corner.
	var l := ins.id_label()
	assert_str(l.text).is_equal("ID: %d" % COURAGEOUS)
	assert_bool(l.is_visible_in_tree()).is_true()
	# Owner, 9 Dec 2026, batch 4 ("a bit bigger") and design review M12: 18 px in the secondary cream, left-aligned
	# with the card, clear of the inner frame.
	assert_int(l.get_theme_font_size("font_size")).is_equal(CardInspector.ID_PX)
	assert_int(CardInspector.ID_PX).is_equal(18)
	assert_object(l.get_theme_color("font_color")).is_equal(Gilt.PARCH)
	var panel := ins.modal().panel
	var card_x: float = (panel.get_global_transform().affine_inverse() * ins._card_box.global_position).x
	assert_float(l.position.x).is_equal_approx(roundf(card_x), 0.5)
	assert_float(l.position.y + l.size.y).is_less_equal(panel.size.y - CardInspector.ID_INSET.y + 0.5)
	assert_float(l.position.y + l.size.y).is_greater(panel.size.y - 40.0)
	ins.close()


func test_card_id_text_is_empty_without_an_id() -> void:
	assert_str(CardInspector.id_text({"name": "x"})).is_empty()
	assert_str(CardInspector.id_text({"id": 234})).is_equal("ID: 234")


func test_card_details_modal_category_tag_has_the_category_icon() -> void:
	for pair in [[COURAGEOUS, "unit"], [PREMONITION, "spell"], [BASIC_WARRIOR, "basic_unit"]]:
		var info: CardInfo = auto_free(CardInfo.new())
		info.show_card(MatchView.def_view(int(pair[0])))
		var tag := info.find_child("CategoryTag", true, false) as GiltTag
		assert_object(tag).is_not_null()
		assert_object(tag.icon_texture).is_not_null()
		assert_object(tag.icon_texture).is_same(CardIcons.category(String(pair[1])))
