extends GdUnitTestSuite
## Owner, 10 Dec 2026 b: #33 the board draws the opponent's chosen table on its top half and the player's on the
## bottom half, split at the field's centre line, and the opponent's face-down cards in their chosen back (a bot's
## deck brings its own pair); #34 the Preview Table shows the empty field with the cards in the Draw zones.

const BIG := Vector2(1600, 1000)
const WIDE := Vector2(1920, 1080)

var host: LocalHost
var gs: GameScreen
var _table_before := ""
var _back_before := ""


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	DeckCosmetics.reset_cache()
	_table_before = Customisation.table_id()
	_back_before = Customisation.card_back_id()
	# This player's own choice for every case: the Coral Lagoon and the Gilded Sun.
	Customisation.set_table("lagoon")
	Customisation.set_card_back("sun")


func after_test() -> void:
	Customisation.set_table(_table_before)
	Customisation.set_card_back(_back_before)


## A bot match (the bot brings Structure deck `bot_deck`), seen from seat 0, laid out at `sz`.
func _bot_match(bot_deck: int, sz: Vector2 = BIG, cfg_extra: Dictionary = {}) -> void:
	host = auto_free(LocalHost.new())
	add_child(host)
	var cfg := {"seed": 7, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bot"], "mode": "bot"}
	cfg.merge(cfg_extra, true)
	host.start(cfg)
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": bot_deck})
	gs = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	gs.skip_effects()
	gs.size = sz
	await await_idle_frame()


# ---------------------------------------------------------------- #33 the halves

func test_bot_match_draws_the_bots_table_on_top_and_mine_below() -> void:
	# Arrange / Act: the bot brings Rotmaw's Doom (its deck's pair: the Scorched Wastes, the Crimson Wyrm).
	await _bot_match(1)
	var bot := DeckCosmetics.for_deck(String(host.series.deck_names[1]), host.series.decks[1])
	assert_str(String(bot["table"])).is_not_equal("lagoon")
	# Assert: [top, bottom] = [the bot's, mine]; the art's own texture is mine, the top half the bot's.
	assert_array(gs.board.table_ids).is_equal([String(bot["table"]), "lagoon"])
	var art := gs.board._table_art()
	assert_object(art.texture).is_same(UIStyle.background_texture(String(Customisation.table("lagoon")["path"])))
	var mat := gs.board.split_mat
	assert_object(art.material).is_same(mat)
	assert_bool(bool(mat.get_shader_parameter("split"))).is_true()
	assert_object(mat.get_shader_parameter("top_tex")).is_same(UIStyle.background_texture(String(Customisation.table(String(bot["table"]))["path"])))
	assert_float(float(mat.get_shader_parameter("dip"))).is_greater(0.0)


func test_each_half_keeps_its_own_tables_veil_and_colour() -> void:
	await _bot_match(1)
	var top := Customisation.table(String(gs.board.table_ids[0]))
	var bottom := Customisation.table("lagoon")
	var mat := gs.board.split_mat
	var keep: Vector2 = mat.get_shader_parameter("keep")
	var desat: Vector2 = mat.get_shader_parameter("desat")
	assert_float(keep.x).is_equal_approx((1.0 - float(top["veil"])) * (1.0 - float(top["recede"])), 0.0001)
	assert_float(keep.y).is_equal_approx((1.0 - float(bottom["veil"])) * (1.0 - float(bottom["recede"])), 0.0001)
	assert_float(desat.x).is_equal_approx(float(top["desat"]), 0.0001)
	assert_float(desat.y).is_equal_approx(float(bottom["desat"]), 0.0001)
	# The full-screen veil rects of the table stand down (folded into the shader: one layer, not three).
	for ch in gs.board.table.get_children():
		if ch is ColorRect:
			assert_bool((ch as ColorRect).visible).is_false()


func test_the_seam_lies_on_the_fields_centre_line() -> void:
	for sz in [BIG, WIDE]:
		await _bot_match(1, sz)
		var art := gs.board._table_art()
		var mat := gs.board.split_mat
		var seam := float(mat.get_shader_parameter("seam"))
		# The UV of the seam maps back to the field's centre line on screen.
		assert_float(art.position.y + seam * art.size.y).is_equal_approx(gs.board.field_center().y, 0.5)
		var soft := float(mat.get_shader_parameter("soft"))
		assert_float(soft * art.size.y).is_equal_approx(GameBoardView.SEAM_SOFT * gs.board.board_scale(), 0.5)
		# Same-sized tables: the opponent's art covers the same rect (identity UVs).
		var uv: Vector4 = mat.get_shader_parameter("top_uv")
		assert_vector(uv).is_equal_approx(Vector4(0, 0, 1, 1), Vector4(0.001, 0.001, 0.001, 0.001))
		gs.free()
		host.free()


func test_the_same_table_on_both_sides_is_one_table() -> void:
	# Arrange: an online-style choice for the bot seat equal to mine.
	await _bot_match(1, BIG, {"cosmetics": [{}, {"table": "lagoon", "back": "sun"}]})
	# Assert: no split, no seam shadow, one table.
	assert_array(gs.board.table_ids).is_equal(["lagoon", "lagoon"])
	assert_bool(bool(gs.board.split_mat.get_shader_parameter("split"))).is_false()
	assert_float(float(gs.board.split_mat.get_shader_parameter("dip"))).is_equal(0.0)


func test_set_tables_swaps_the_halves_and_places_the_seam() -> void:
	await _bot_match(1)
	# Act
	gs.board.set_tables("storm", "volcano")
	# Assert
	assert_array(gs.board.table_ids).is_equal(["storm", "volcano"])
	assert_str(String(gs.board.table.name)).is_equal("Table_volcano")
	var art := gs.board._table_art()
	assert_object(art.texture).is_same(UIStyle.background_texture(String(Customisation.table("volcano")["path"])))
	assert_object(gs.board.split_mat.get_shader_parameter("top_tex")).is_same(UIStyle.background_texture(String(Customisation.table("storm")["path"])))


func test_an_unknown_table_id_draws_the_default_table() -> void:
	await _bot_match(1)
	gs.board.set_tables("retired_table", "lagoon")
	assert_array(gs.board.table_ids).is_equal([Customisation.DEFAULT_TABLE, "lagoon"])


func test_seam_and_cover_maths() -> void:
	var su := GameBoardView.seam_uv(Rect2(0, -100, 1000, 1200), 500.0, 60.0)
	assert_vector(su).is_equal_approx(Vector2(0.5, 0.05), Vector2(0.0001, 0.0001))
	assert_vector(GameBoardView.seam_uv(Rect2(), 10.0, 5.0)).is_equal(Vector2(0.5, 0.0))
	# A taller texture over a square rect: the middle square of it.
	var cu := GameBoardView.cover_uv(Vector2(100, 200), Vector2(50, 50))
	assert_vector(cu).is_equal_approx(Vector4(0.0, 0.25, 1.0, 0.5), Vector4(0.0001, 0.0001, 0.0001, 0.0001))
	assert_float(GameBoardView.table_keep({"veil": 0.5, "recede": 0.5})).is_equal_approx(0.25, 0.0001)


# ---------------------------------------------------------------- #33 the backs

func test_the_opponents_piles_and_hand_show_their_back_mine_show_mine() -> void:
	await _bot_match(1)
	var bot_back := String(DeckCosmetics.for_deck(String(host.series.deck_names[1]), host.series.decks[1])["back"])
	assert_str(bot_back).is_not_equal("sun")
	assert_array(gs.board.side_backs).is_equal([bot_back, "sun"])
	for zt in GameBoardView.PILE_ZONES:
		assert_str((gs.board.piles[0][zt[0]] as PileStack).back_id).is_equal(bot_back)
		assert_str((gs.board.piles[1][zt[0]] as PileStack).back_id).is_equal("sun")
	assert_str(gs.board.opp_hand_box.back_id).is_equal(bot_back)
	assert_str(gs.board.back_of(1)).is_equal(bot_back)
	assert_str(gs.board.back_of(0)).is_equal("sun")


func test_a_face_down_set_card_shows_its_owners_back() -> void:
	await _bot_match(1)
	# Every field card widget of a side carries that side's back (a set card paints with it).
	for k in gs.board.slots:
		var side := int(String(k).split(":")[0])
		var w: CardWidget = gs.board.slots[k]["widget"]
		assert_str(w.back_id).is_equal(gs.board.side_backs[side])


func test_card_widget_back_follows_the_view_then_back_id() -> void:
	var w: CardWidget = auto_free(CardWidget.new().setup({"hidden": true, "zone": "hand"}, "back"))
	var k0 := w.face_key()
	w.back_id = "wyrm"
	assert_str(w.shown_back()).is_equal("wyrm")
	assert_int(w.face_key()).is_not_equal(k0)   # a new back repaints the face
	w.setup({"hidden": true, "zone": "hand", "card_back": "tide"}, "back")
	assert_str(w.shown_back()).is_equal("tide")


func test_cosmetics_of_falls_back_to_my_choice_without_a_seat_entry() -> void:
	# No cosmetics in the config: neither seat has its own pair, both are this player's.
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 7, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	gs = auto_free(GameScreen.new())
	add_child(gs)
	await gs.attach(host.seats[0])
	gs.skip_effects()
	await await_idle_frame()
	assert_dict(gs.board.cosmetics_of(1)).is_equal({"table": "lagoon", "back": "sun"})
	assert_array(gs.board.table_ids).is_equal(["lagoon", "lagoon"])


func test_customisation_validates_remote_choices() -> void:
	assert_dict(Customisation.valid_cosmetics({"table": "storm", "back": "tide"})).is_equal({"table": "storm", "back": "tide"})
	assert_dict(Customisation.valid_cosmetics({"table": "dragon", "back": "tide"})).is_empty()   # a retired table
	assert_dict(Customisation.valid_cosmetics({"table": "storm", "back": "nope"})).is_empty()
	assert_dict(Customisation.valid_cosmetics(null)).is_empty()
	assert_dict(Customisation.local_cosmetics()).is_equal({"table": "lagoon", "back": "sun"})


# ---------------------------------------------------------------- #33 online

func test_host_takes_the_seated_guests_choice_only() -> void:
	# Arrange: a host holding a lobby, the guest seated as peer 5.
	var net: NetSession = auto_free(NetSession.new())
	add_child(net)
	await await_idle_frame()
	net._start_series({"seed": 1, "best_of": 1, "deck_mode": "starter", "mode": "lan", "host_name": "Ana"}, true)
	net.remote_peer = 5
	# Act / Assert: a stranger's and junk are ignored; the guest's is kept for their seat.
	assert_bool(net.guest_cosmetics_from(9, {"table": "storm", "back": "tide"})).is_false()
	assert_bool(net.guest_cosmetics_from(5, {"table": 7, "back": "tide"})).is_false()
	assert_dict(net.guest_cosmetics).is_empty()
	assert_bool(net.guest_cosmetics_from(5, {"table": "storm", "back": "tide"})).is_true()
	net.remote_peer = 0
	assert_dict(net.guest_cosmetics).is_equal({"table": "storm", "back": "tide"})
	assert_dict(net.series.seat_cosmetics(NetSession.CLIENT_SEAT)).is_equal({"table": "storm", "back": "tide"})
	# The host's own seat carries the host's choice from the start.
	assert_dict(net.series.seat_cosmetics(NetSession.HOST_SEAT)).is_equal({"table": "lagoon", "back": "sun"})


func test_lobby_start_gives_both_players_their_own_choice() -> void:
	# Arrange
	var net: NetSession = auto_free(NetSession.new())
	add_child(net)
	await await_idle_frame()
	net._start_series({"seed": 1, "best_of": 1, "deck_mode": "starter", "mode": "lan", "host_name": "Ana"}, true)
	net.remote_peer = 5
	net.guest_ready = true
	net.guest_deck_mode = "starter"
	net.guest_cosmetics = {"table": "storm", "back": "tide"}
	# Act
	var err := net.start_lobby_series()
	net.remote_peer = 0
	# Assert
	assert_str(err).is_empty()
	var cos: Array = net.series.view_for(1)["cosmetics"]
	assert_dict(cos[0]).is_equal({"table": "lagoon", "back": "sun"})
	assert_dict(cos[1]).is_equal({"table": "storm", "back": "tide"})


# ---------------------------------------------------------------- #34 the Preview Table

func _preview(sz: Vector2) -> TablePreview:
	var holder: Control = auto_free(Control.new())
	holder.size = sz
	add_child(holder)
	var pv := TablePreview.new()
	holder.add_child(pv)
	pv.size = sz
	await await_idle_frame()
	return pv


func test_preview_shows_every_empty_zone_and_pile_of_the_field() -> void:
	var pv := await _preview(BIG)
	assert_int(pv.zones.size()).is_equal(2 * (6 + 3 + 4))
	for k in pv.zones:
		var z: CardWidget = pv.zones[k]
		assert_bool(z.view.is_empty()).is_true()   # the match's empty-zone drawing
		assert_bool(Rect2(Vector2.ZERO, BIG).encloses(z.get_rect())).override_failure_message(k).is_true()
	for side in 2:
		assert_int(pv.piles[side].size()).is_equal(GameBoardView.PILE_ZONES.size())
	# No loose cards "randomly on the side" any more.
	assert_object(pv.find_child("Cards", false, false)).is_null()


func test_preview_cards_lie_in_the_draw_zones() -> void:
	var pv := await _preview(BIG)
	for side in 2:
		for zt in GameBoardView.PILE_ZONES:
			var ps: PileStack = pv.piles[side][zt[0]]
			assert_int(ps.count).is_equal(TablePreview.DRAW_CARDS if zt[0] == "draw" else 0)
			assert_str(ps.back_id).is_empty()   # the chosen back
		var draw: PileStack = pv.piles[side]["draw"]
		var want := pv.to_window(FieldGeo.pile_rect(side == 1, "draw"))
		assert_vector(draw.position).is_equal_approx(want.position, Vector2(0.01, 0.01))
		assert_vector(draw.size).is_equal_approx(want.size, Vector2(0.01, 0.01))


func test_preview_field_is_centred_and_clear_of_the_close_button() -> void:
	for sz in [BIG, WIDE]:
		var pv := await _preview(sz)
		var f := pv.to_window(FieldGeo.board_rect())
		assert_float(f.get_center().x).is_equal_approx(sz.x / 2.0, 1.0)
		var close := pv.get_node("Close") as Control
		assert_float(f.end.y).is_less_equal(close.position.y)
		assert_float(f.position.y).is_greater_equal(TablePreview.MARGIN - 0.5)
		# The zones keep the match's proportions (sized, not stretched).
		var unit: CardWidget = pv.zones["1:unit:0"]
		assert_float(unit.size.x / unit.size.y).is_equal_approx(1.0, 0.001)
