extends GdUnitTestSuite
## The campaign map screen (owner, 9 Dec 2026, second round of map feedback): the rooms are real card faces, each
## room's badge is a child of its tilted card, the HUD's health pill shows one number, gold has the coin, the cog
## sits in a pill like the stats, the reachable rooms glow in the game's "can act" blue, and the map art is
## smaller than the screen with every room on it.

const CODE := "LEGN2026"


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_map"
	CampaignRun.delete_save()
	CardDB.ensure_loaded()


func after_test() -> void:
	CampaignRun.delete_save()


func _run() -> CampaignRun:
	var r := CampaignRun.create(CODE)
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.state = "map"
	r.hp = 47
	r.gold = 128
	return r


func _screen(r: CampaignRun) -> CampaignMapScreen:
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	return s


func test_fight_and_boss_rooms_show_the_real_card_face() -> void:
	var r := _run()
	var s := _screen(r)
	var fights := 0
	for room in r.map["rooms"]:
		var kind := String(room["kind"])
		var node: CampaignMapScreen.MapRoom = s.rooms[int(room["id"])]
		if kind in ["combat", "elite", "boss"]:
			fights += 1
			assert_object(node.card).is_instanceof(CardWidget)
			var cw := node.card as CardWidget
			assert_int(int(cw.view.get("id", -1))).is_equal(int(room["art"]))
			assert_bool(cw.view.is_empty()).is_false()
			# Scaled to the room's card size on the map (the boss bigger; an elite a bit bigger, batch 4).
			var want := CampaignMapScreen.card_size(kind)
			var shown: Vector2 = cw.size * (cw.get_parent() as Control).scale
			assert_float(shown.x).is_equal_approx(want.x, 0.5)
			assert_float(shown.y).is_equal_approx(want.y, 0.5)
			# The card face takes the burn (a room entered is charred).
			assert_object(cw.material).is_instanceof(ShaderMaterial)
		elif kind == "unknown":
			assert_object(node.card).is_instanceof(TextureRect)
	assert_int(fights).is_greater(0)


func test_each_rooms_badge_is_a_child_of_its_tilted_card_on_its_bottom_edge() -> void:
	var r := _run()
	var s := _screen(r)
	var tilted := 0
	for room in r.map["rooms"]:
		var kind := String(room["kind"])
		var node: CampaignMapScreen.MapRoom = s.rooms[int(room["id"])]
		var badge := node.find_child("NodeBadge", true, false) as Control
		assert_object(badge).is_not_null()
		assert_object(badge.get_parent()).is_same(node.tilt)
		assert_bool(node.tilt.is_ancestor_of(node.card)).is_true()
		# Centred on the card's bottom edge.
		var foot: float = node.tilt.size.y
		assert_float(badge.position.y + badge.size.y / 2.0).is_equal_approx(foot, 0.5)
		assert_float(badge.position.x + badge.size.x / 2.0).is_equal_approx(node.tilt.size.x / 2.0, 0.5)
		if kind != "boss":
			assert_float(node.tilt.rotation_degrees).is_equal_approx(float(room.get("rot", 0.0)), 0.001)
			if absf(node.tilt.rotation_degrees) > 0.01:
				tilted += 1
	assert_int(tilted).is_greater(0)


func test_health_pill_shows_the_current_number_alone() -> void:
	var s := _screen(_run())
	var pill := s.find_child("StatHP", true, false)
	assert_object(pill).is_not_null()
	var v := pill.find_child("Value", true, false) as Label
	assert_str(v.text).is_equal("47")
	assert_str(v.text).not_contains("/")


func test_gold_pill_and_the_preview_use_the_coin() -> void:
	var r := _run()
	var s := _screen(r)
	var pill := s.find_child("StatGold", true, false)
	var icons := pill.find_children("*", "TextureRect", true, false)
	assert_int(icons.size()).is_equal(1)
	assert_object((icons[0] as TextureRect).texture).is_same(Gilt.icon("coins"))
	assert_str((pill.find_child("Value", true, false) as Label).text).is_equal("128")
	# The hovered room's preview: its gold chip has the coin too.
	var fight := -1
	for room in r.map["rooms"]:
		if String(room["kind"]) == "combat":
			fight = int(room["id"])
			break
	var pv := s.preview as CampaignMapScreen.EncounterPreview
	pv.show_room(r, fight)
	var coins := 0
	for t in pv.find_children("*", "TextureRect", true, false):
		if (t as TextureRect).texture == Gilt.icon("coins"):
			coins += 1
		assert_object((t as TextureRect).texture).is_not_same(Gilt.icon("gem"))
	assert_int(coins).is_equal(1)


func test_the_cog_sits_in_a_pill_like_the_stats() -> void:
	var s := _screen(_run())
	var cog := s.find_child("MenuButton", true, false)
	assert_object(cog).is_instanceof(MenuCog)
	var pill := cog.get_parent() as PanelContainer
	assert_object(pill).is_not_null()
	assert_str(pill.name).is_equal("CogPill")
	var hp := s.find_child("StatHP", true, false) as PanelContainer
	assert_object(pill.get_parent()).is_same(hp.get_parent())
	var a := pill.get_theme_stylebox("panel") as StyleBoxFlat
	var b := hp.get_theme_stylebox("panel") as StyleBoxFlat
	assert_object(a.bg_color).is_equal(b.bg_color)
	assert_object(a.border_color).is_equal(b.border_color)
	assert_int(a.corner_radius_top_left).is_equal(b.corner_radius_top_left)
	assert_float(pill.get_combined_minimum_size().y).is_equal(hp.get_combined_minimum_size().y)


func test_menu_offers_abandon_campaign() -> void:
	var s := _screen(_run())
	var dd := s._open_menu(s.find_child("MenuButton", true, false))
	assert_object(dd).is_not_null()
	var texts := []
	# The rows draw their own text (GiltDropdown's row `label`).
	for n in dd.find_children("*", "", true, false):
		if n.get("label") is String:
			texts.append(String(n.get("label")))
	assert_array(texts).contains(["Abandon campaign"])
	assert_array(texts).not_contains(["Abandon run"])
	dd.close()


func test_reachable_rooms_glow_in_the_can_act_blue_and_others_do_not() -> void:
	var r := _run()
	var s := _screen(r)
	var can := r.reachable()
	assert_array(can).is_not_empty()
	for id in s.rooms:
		var node: CampaignMapScreen.MapRoom = s.rooms[id]
		assert_bool(node.reachable).is_equal(id in can)
		# The glow breathes (redrawn each frame) only on a room that can be entered.
		assert_bool(node.is_processing()).is_equal(id in can and not UIStyle.reduce_motion)
	# One glow in the game's "can act" blue: the gold rim and the dark halo of the old look are gone.
	var consts: Dictionary = load("res://src/ui/campaign/campaign_map_screen.gd").get_script_constant_map()
	assert_bool(consts.has("REACH_RIM")).is_false()
	assert_bool(consts.has("REACH_HALO")).is_false()


func test_map_art_is_smaller_than_the_screen_and_holds_every_room() -> void:
	var r := _run()
	var s := _screen(r)
	var art := s.find_child("MapArt", true, false) as TextureRect
	assert_str(art.texture.resource_path).ends_with("map_background.webp")
	assert_float(art.size.y).is_less(CampaignMapScreen.STAGE.y)
	# Centred on the screen's height.
	assert_float(art.position.y + art.size.y / 2.0).is_equal_approx(CampaignMapScreen.STAGE.y / 2.0, 0.5)
	# Its own shape, widened at most a little to hold the floors.
	assert_float(art.size.x / art.size.y).is_between(MapLayout.ART_ASPECT, MapLayout.ART_ASPECT * 1.2)
	var rect := Rect2(art.position, art.size)
	for room in r.map["rooms"]:
		var node: Control = s.rooms[int(room["id"])]
		var rr := CampaignMapScreen.room_rect(String(room["kind"]), s.room_centre(int(room["id"])))
		assert_bool(rect.encloses(rr)).override_failure_message("room %d %s outside the art %s" % [room["id"], rr, rect]).is_true()
		assert_object(node).is_not_null()
	assert_bool(rect.has_point(s.room_centre(-1))).is_true()
	# The dark warm gradient behind it fills the screen.
	var back := s.find_child("Backdrop", false, false) as TextureRect
	assert_object(back.texture).is_instanceof(GradientTexture2D)
	assert_object(back.size).is_equal(s.size)


# ---------------------------------------------------------------- owner feedback, 9 Dec 2026 (batch 4)

func test_menu_offers_quit_plain_and_abandon_red() -> void:
	# Arrange
	var s := _screen(_run())
	# Act
	var dd := s._open_menu(s.find_child("MenuButton", true, false))
	# Assert: the seed line, Main menu, Quit (both keep the run: plain), Abandon campaign (ends it: red).
	assert_array(dd.rows.map(func(r): return String(r.label)).slice(1)).is_equal(["Main menu", "Quit", "Abandon campaign"])
	assert_array(dd.rows.map(func(r): return r.danger)).is_equal([false, false, false, true])
	dd.close()


func test_choosing_quit_asks_main_to_save_and_quit() -> void:
	# Arrange
	var s := _screen(_run())
	var asked := [0]
	s.quit_requested.connect(func(): asked[0] += 1)
	var dd := s._open_menu(s.find_child("MenuButton", true, false))
	# Act
	dd.chosen.emit("quit")
	# Assert
	assert_int(asked[0]).is_equal(1)


func test_a_hovered_room_never_draws_over_the_players_marker() -> void:
	# Arrange: the player stands on a room; every room is drawn under PinnedNodes, the marker after it.
	var r := _run()
	var first: int = r.reachable()[0]
	r.enter(first)
	r.finish_unknown()
	r.just_done = -1
	var s := _screen(r)
	var stand: CampaignMapScreen.MapRoom = s.rooms[r.position]
	# Act: hover the room under the marker.
	stand.set_hover(true)
	# Assert: it rose over its neighbours (last in PinnedNodes) without a z_index, and the marker is still drawn last.
	var pinned := s.find_child("PinnedNodes", true, false)
	assert_int(stand.get_index()).is_equal(pinned.get_child_count() - 1)
	assert_int(stand.z_index).is_equal(0)
	assert_int(s.marker.z_index).is_equal(0)
	assert_bool(s.marker.get_index() > pinned.get_index()).is_true()
	assert_object(s.marker.get_parent()).is_same(pinned.get_parent())


func test_fight_rooms_show_their_campaign_decks_main_card_and_name() -> void:
	var r := _run()
	var s := _screen(r)
	for room in r.map["rooms"]:
		if String(room["kind"]) in ["combat", "elite", "boss"]:
			var dk := CampaignDecks.by_id(CampaignDecks.load_all(), String(room["deck_id"]))
			var node: CampaignMapScreen.MapRoom = s.rooms[int(room["id"])]
			assert_int(int((node.card as CardWidget).view.get("id", -1))).is_equal(int(dk["main_card"]))
			s._on_room_hovered(int(room["id"]), true)
			assert_str((s.preview as CampaignMapScreen.EncounterPreview)._title.text).is_equal(String(dk["name"]))


## Owner, 9 Dec 2026, batch 4: the ? and rest rooms show their own card backs (the "?" and the campfire drawn in), at a
## combat's card size, with no mark drawn over them.
func test_unknown_and_rest_rooms_show_their_own_card_backs() -> void:
	var r := _run()
	var s := _screen(r)
	var seen := {}
	for room in r.map["rooms"]:
		var kind := String(room["kind"])
		if not (kind in ["unknown", "rest"]):
			continue
		var node: CampaignMapScreen.MapRoom = s.rooms[int(room["id"])]
		assert_object(node.card).is_instanceof(TextureRect)
		assert_str((node.card as TextureRect).texture.resource_path).is_equal(String(CampaignMapScreen.BACK_ART[kind]))
		assert_int(node.card.get_child_count()).is_equal(0)
		assert_vector(node.card.size).is_equal(CampaignMapScreen.CARD)
		assert_bool(node.token).is_false()
		seen[kind] = true
	assert_int(seen.size()).is_equal(2)


func test_the_boss_is_marked_with_a_bigger_skull_and_crossbones() -> void:
	# Arrange
	var r := _run()
	var s := _screen(r)
	var boss: CampaignMapScreen.MapRoom = s.rooms[int(r.map["boss"])]
	var normal: CampaignMapScreen.MapRoom = s.rooms[r.reachable()[0]]
	# Assert: the icon everywhere the boss is marked (badge, legend, preview, track), and the badge bigger.
	assert_str(String(CampaignMapScreen.KIND_ICON["boss"])).is_equal("skull-crossbones")
	assert_object(Gilt.icon("skull-crossbones")).is_not_null()
	var bb := boss.find_child("NodeBadge", true, false) as CampaignMapScreen.Badge
	var nb := normal.find_child("NodeBadge", true, false) as CampaignMapScreen.Badge
	assert_str(bb.icon_name).is_equal("skull-crossbones")
	assert_float(bb.size.x).is_greater(nb.size.x)
	assert_float(bb.size.x * bb.icon_k).is_greater(nb.size.x * nb.icon_k)
	var legend_icons := s.find_child("MapLegend", true, false).find_children("*", "", true, false) \
		.filter(func(n): return n is CampaignMapScreen.Badge).map(func(b): return b.icon_name)
	assert_array(legend_icons).contains(["skull-crossbones"])
	assert_array(legend_icons).not_contains(["crown"])
	s._on_room_hovered(int(r.map["boss"]), true)
	var pv := s.preview as CampaignMapScreen.EncounterPreview
	assert_object(pv._icon.texture).is_same(Gilt.icon("skull-crossbones"))
	assert_float(pv._icon.custom_minimum_size.x).is_greater(CampaignMapScreen.PREVIEW_ICON)
	# The badge stays inside the boss room's space (no overlap with other rooms: room_rect).
	var rr := CampaignMapScreen.room_rect("boss", Vector2.ZERO)
	assert_float(rr.end.y).is_greater_equal(CampaignMapScreen.BOSS_CARD.y / 2.0 + CampaignMapScreen.BOSS_BADGE / 2.0)


func test_the_preview_stays_on_screen_for_every_room() -> void:
	var r := _run()
	var s := _screen(r)
	var stage := Rect2(Vector2.ZERO, CampaignMapScreen.STAGE)
	for room in r.map["rooms"]:
		s._on_room_hovered(int(room["id"]), true)
		var pv := s.preview as Control
		assert_bool(stage.encloses(Rect2(pv.position, pv.size))).override_failure_message("room %d: %s" % [room["id"], Rect2(pv.position, pv.size)]).is_true()
		assert_float(pv.size.x).is_equal(CampaignMapScreen.EncounterPreview.WIDTH)


## Owner, 9 Dec 2026, batch 4: elites a bit bigger than combats; elites and the boss outlined red on hover, ? rooms
## purple, combats in the usual pale gold.
func test_batch4_elite_cards_are_bigger_and_hover_colours_follow_the_kind() -> void:
	assert_float(CampaignMapScreen.ELITE_CARD.x).is_greater(CampaignMapScreen.CARD.x)
	assert_float(CampaignMapScreen.ELITE_CARD.x / CampaignMapScreen.ELITE_CARD.y).is_equal_approx(2.0 / 3.0, 0.01)
	assert_object(CampaignMapScreen.hover_line("elite")).is_equal(CampaignMapScreen.HOVER_DANGER)
	assert_object(CampaignMapScreen.hover_line("boss")).is_equal(CampaignMapScreen.HOVER_DANGER)
	assert_object(CampaignMapScreen.hover_line("unknown")).is_equal(CampaignMapScreen.HOVER_UNKNOWN)
	assert_object(CampaignMapScreen.hover_line("combat")).is_equal(CampaignMapScreen.HOVER_LINE)


## Owner, 9 Dec 2026, batch 4: right-clicking a fight's card on the map opens its card details; a ? or rest room has
## no card face and opens nothing.
func test_right_clicking_a_fights_card_opens_its_details() -> void:
	var r := _run()
	var s := _screen(r)
	var fight := -1
	var other := -1
	for room in r.map["rooms"]:
		var k := String(room["kind"])
		if fight == -1 and k in ["combat", "elite"]:
			fight = int(room["id"])
		elif other == -1 and k in ["unknown", "rest"]:
			other = int(room["id"])
	assert_object(s.inspect_room(other)).is_null()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	(s.rooms[fight] as CampaignMapScreen.MapRoom)._gui_input(ev)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(CardInspector.topmost()._card.get("id", -1))).is_equal(int(r.room(fight)["art"]))
	CardInspector.close_all()
