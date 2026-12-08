extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, third list (design/ui-feedback-2026-12-07c.md), the field and sidebar notes:
## D10 the own player plate shows no "You" tag (a bot keeps "Bot"); D11 "OPPONENT'S TURN" in the turn panel
## fits beside the duel clock (shrunk only as far as it must); D15 the table art fills the room left of the
## right-hand panels (its right edge at their edge, not centred on the field) under a lighter darkening.

## The field's table art size (every table jpg is 2967 x 2156).
const TEX := Vector2(2967, 2156)
## The 1080p layout and the smallest supported window (the 1600 x 1000 base).
const BIG := Vector2(1920, 1080)
const SMALL := Vector2(1600, 1000)
## The darkening before D15 (FieldShade's veil and vignette rim).
const OLD_VEIL := 0.4
const OLD_RIM := 0.878

var host: LocalHost
var gs: GameScreen


func _attach(sz: Vector2) -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 7, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bot"], "mode": "bot"})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	gs = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	gs.skip_effects()
	# The screen takes the viewport's size on entering the tree: size it for the case under test.
	gs.size = sz
	await await_idle_frame()
	assert_vector(gs.size).is_equal(sz)


## The eyebrow's drawn text width at its current font and size.
func _eyebrow_text_w() -> float:
	var l := gs.sidebar.turn_eyebrow
	var f: Font = l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Shows whose turn it is as seat `active` (the view's active seat swapped for the test) and lets it lay out.
func _show_turn_of(active: int) -> void:
	gs.mv["active"] = active
	gs.sidebar.render_turnbar()
	await await_idle_frame()
	await await_idle_frame()


# ---------------------------------------------------------------- D10

func test_own_plate_seat_tag_is_empty() -> void:
	await _attach(SMALL)
	assert_str(gs.board.seat_tag(gs.me())).is_empty()
	var mine: PlayerPlate = gs.board.plates[1]
	assert_str(mine.next_label.text).is_empty()
	# The empty tag takes no room: the name has the row.
	assert_bool(mine.next_label.visible).is_false()


func test_bot_opponent_plate_keeps_bot_tag() -> void:
	await _attach(SMALL)
	gs.pv(1 - gs.me())["name"] = "Morgana"
	gs.board.render()
	assert_str(gs.board.seat_tag(1 - gs.me())).is_equal("Bot")
	var theirs: PlayerPlate = gs.board.plates[0]
	assert_str(theirs.next_label.text).is_equal("Bot")
	assert_bool(theirs.next_label.visible).is_true()


func test_bot_named_bot_shows_no_second_bot_tag() -> void:
	# Evidence 2026-12-07d: the bot's plate read "BOT ... Bot" (CLAUDE.md: no duplicated information).
	await _attach(SMALL)
	assert_str(String(gs.pv(1 - gs.me())["name"])).is_equal("Bot")
	assert_str(gs.board.seat_tag(1 - gs.me())).is_empty()
	var theirs: PlayerPlate = gs.board.plates[0]
	assert_bool(theirs.next_label.visible).is_false()


func test_empty_tag_hides_the_tag_and_a_new_tag_shows_it() -> void:
	var plate: PlayerPlate = auto_free(PlayerPlate.new())
	plate.set_tag("")
	assert_bool(plate.next_label.visible).is_false()
	plate.set_tag("Bot")
	assert_bool(plate.next_label.visible).is_true()
	assert_str(plate.next_label.text).is_equal("Bot")


# ---------------------------------------------------------------- D11

func test_opponent_turn_text_fits_beside_the_clock_at_1080p() -> void:
	await _attach(BIG)
	await _show_turn_of(1 - gs.me())
	var l := gs.sidebar.turn_eyebrow
	assert_str(l.text).is_equal("OPPONENT'S TURN")
	assert_float(l.size.x).is_greater(0.0)
	assert_float(_eyebrow_text_w()).is_less_equal(l.size.x)
	# It never lands under the clock box.
	assert_float(l.get_global_rect().end.x).is_less_equal(gs.sidebar.clock_view.get_global_rect().position.x)
	assert_int(l.get_theme_font_size("font_size")).is_greater_equal(9)


func test_opponent_turn_text_fits_beside_the_clock_at_smallest_window() -> void:
	await _attach(SMALL)
	await _show_turn_of(1 - gs.me())
	var l := gs.sidebar.turn_eyebrow
	assert_str(l.text).is_equal("OPPONENT'S TURN")
	assert_float(_eyebrow_text_w()).is_less_equal(l.size.x)
	assert_int(l.get_theme_font_size("font_size")).is_greater_equal(9)


func test_your_turn_text_keeps_its_full_size() -> void:
	await _attach(SMALL)
	await _show_turn_of(gs.me())
	var l := gs.sidebar.turn_eyebrow
	assert_str(l.text).is_equal("YOUR TURN")
	assert_int(l.get_theme_font_size("font_size")).is_equal(12)
	assert_float(_eyebrow_text_w()).is_less_equal(l.size.x)


# ---------------------------------------------------------------- D15

func test_table_art_fills_the_room_left_of_the_panels_not_the_field_centre() -> void:
	for sz in [BIG, SMALL]:
		var free := GameBoardView.free_room(sz.x, sz.y)
		assert_float(free.position.x).is_equal(0.0)
		assert_float(free.end.x).is_equal_approx(sz.x - FieldGeo.SIDEBAR_W, 0.01)
		var ar := GameBoardView.art_rect(free, TEX)
		# Covers the whole free room (left edge at or past the screen's left, full height) ...
		assert_bool(ar.grow(0.01).encloses(free)).is_true()
		# ... its right edge on the panels' edge, so none of it is lost under them ...
		assert_float(ar.end.x).is_equal_approx(free.end.x, 0.01)
		assert_float(ar.size.x / ar.size.y).is_equal_approx(TEX.x / TEX.y, 0.001)
		# ... and not centred on the field room any more (it moved left).
		var field := FieldGeo.field_room(sz.x, sz.y)
		assert_float(ar.get_center().x).is_less(field.get_center().x - 1.0)


func test_board_lays_the_table_art_on_the_free_room() -> void:
	await _attach(BIG)
	var art: TextureRect = gs.board.table.get_child(0)
	var r := Rect2(art.position, art.size)
	assert_float(r.end.x).is_equal_approx(BIG.x - FieldGeo.SIDEBAR_W, 0.5)
	assert_float(r.position.x).is_less_equal(0.01)
	assert_float(r.position.y).is_less_equal(0.01)
	assert_float(r.end.y).is_greater_equal(BIG.y - 0.01)


func test_field_darkening_is_lighter_than_before() -> void:
	assert_float(FieldShade.VEIL_A).is_less_equal(OLD_VEIL * 2.0 / 3.0)
	assert_float(FieldShade.RIM_A).is_less_equal(OLD_RIM * 2.0 / 3.0)
	var shade: FieldShade = auto_free(FieldShade.new())
	var m := shade.material as ShaderMaterial
	assert_float(float(m.get_shader_parameter("veil"))).is_equal_approx(FieldShade.VEIL_A, 0.0001)
	assert_float(float(m.get_shader_parameter("rim"))).is_equal_approx(FieldShade.RIM_A, 0.0001)


func test_every_table_veil_is_a_quarter_lighter_than_before() -> void:
	# D15: each table's own veil and match recede were 0.32-0.42 and 0.06-0.1 before the third list of 7 Dec.
	var old := {"ruins": [0.36, 0.06], "volcano": [0.32, 0.08], "lagoon": [0.42, 0.1], "storm": [0.32, 0.07]}
	for t in Customisation.TABLES:
		var was: Array = old[String(t["id"])]
		assert_float(float(t["veil"])).is_less_equal(float(was[0]) * 0.76)
		assert_float(float(t["recede"])).is_less_equal(float(was[1]) * 0.85)
