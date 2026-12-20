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
	UIStyle.reduce_motion = false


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
		var node: MapRoom = s.rooms[int(room["id"])]
		if kind in ["combat", "elite", "boss"]:
			fights += 1
			assert_object(node.card).is_instanceof(CardWidget)
			var cw := node.card as CardWidget
			assert_int(int(cw.view.get("id", -1))).is_equal(int(room["art"]))
			assert_bool(cw.view.is_empty()).is_false()
			# Scaled to the room's card size on the map (the boss bigger; an elite a bit bigger, batch 4).
			var want := MapRoom.card_size(kind)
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
		var node: MapRoom = s.rooms[int(room["id"])]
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


## Owner, 10 Dec 2026: the map's top is the series pages' top bar (GiltTopBar): the road's title in its middle, the
## floor track at its left, and at its right HP, gold, the deck and the cog, SeriesPage.TOOL_GAP apart.
func test_the_top_bar_holds_the_title_progress_hp_gold_deck_and_cog() -> void:
	# Arrange / act
	var s := _screen(_run())
	await await_idle_frame()
	# Assert
	var bar := s.find_child("MapTopBar", true, false) as GiltTopBar
	assert_object(bar).is_not_null()
	assert_object(bar.size).is_equal(Vector2(CampaignMapScreen.STAGE.x, GiltTopBar.H))
	assert_str((bar.title_box.find_child("TitleLabel", true, false) as Label).text).is_equal(CampaignRun.TITLE.to_upper())
	assert_object(s.find_child("FloorTrack", true, false).get_parent()).is_same(bar.left_box)
	var names := bar.right_box.get_children().map(func(c): return String(c.name))
	assert_array(names).is_equal(["StatHP", "StatGold", "DeckButton", "AppendixButton", "MenuButton"])   # #27, 14 Dec 2026
	assert_object(s.find_child("MenuButton", true, false)).is_instanceof(MenuCog)
	assert_int(bar.right_box.get_theme_constant("separation")).is_equal(SeriesPage.TOOL_GAP)
	assert_bool((s.find_child("DeckButton", true, false) as BaseButton).disabled).is_false()
	# The map art starts under the band; nothing else of the old HUD is left.
	assert_float((s.find_child("MapArt", true, false) as Control).position.y).is_greater_equal(GiltTopBar.H)
	for old in ["HudShade", "ActTitle", "CogPill"]:
		assert_object(s.find_child(old, true, false)).override_failure_message(old).is_null()


func test_the_deck_icon_opens_the_runs_deck() -> void:
	var s := _screen(_run())
	(s.find_child("DeckButton", true, false) as BaseButton).pressed.emit()
	var modal := s.find_children("*", "GiltModal", false, false)
	assert_int(modal.size()).is_equal(1)
	(modal[0] as Node).free()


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
		var node: MapRoom = s.rooms[id]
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
	assert_str(art.texture.resource_path).ends_with("map_parchment.webp")
	assert_float(art.size.y).is_less(CampaignMapScreen.STAGE.y)
	# Centred on the screen's height under the top bar (owner, 10 Dec 2026).
	assert_float(art.position.y + art.size.y / 2.0).is_equal_approx((CampaignMapScreen.STAGE.y + GiltTopBar.H) / 2.0, 0.5)
	assert_float(art.position.y).is_greater_equal(GiltTopBar.H)
	# Its own shape, widened at most a little to hold the floors.
	assert_float(art.size.x / art.size.y).is_between(MapLayout.ART_ASPECT, MapLayout.ART_ASPECT * 1.2)
	var rect := Rect2(art.position, art.size)
	for room in r.map["rooms"]:
		var node: Control = s.rooms[int(room["id"])]
		var rr := MapRoom.room_rect(String(room["kind"]), s.room_centre(int(room["id"])))
		assert_bool(rect.encloses(rr)).override_failure_message("room %d %s outside the art %s" % [room["id"], rr, rect]).is_true()
		assert_object(node).is_not_null()
	assert_bool(rect.has_point(s.room_centre(-1))).is_true()
	# The wooden table behind it fills the screen (owner, 10 Dec 2026), tiled.
	var back := s.find_child("Backdrop", false, false) as TextureRect
	assert_str(back.texture.resource_path).ends_with("wood_table.webp")
	assert_int(back.stretch_mode).is_equal(TextureRect.STRETCH_TILE)
	assert_object(back.size).is_equal(s.size)


# ---------------------------------------------------------------- owner feedback, 9 Dec 2026 (batch 4)

func test_menu_offers_quit_plain_and_abandon_red() -> void:
	# Arrange
	var s := _screen(_run())
	# Act
	var dd := s._open_menu(s.find_child("MenuButton", true, false))
	# Assert: the seed line, Settings (owner, 10 Dec 2026), Main menu, Quit to desktop (batch b #32; both keep the run:
	# plain), Abandon campaign (ends it: red).
	assert_array(dd.rows.map(func(r): return String(r.label)).slice(1)).is_equal(["Settings", "Main menu", "Quit to desktop",
		"Abandon campaign"])
	assert_array(dd.rows.map(func(r): return r.danger)).is_equal([false, false, false, false, true])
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
	var stand: MapRoom = s.rooms[r.position]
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
			var node: MapRoom = s.rooms[int(room["id"])]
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
		var node: MapRoom = s.rooms[int(room["id"])]
		assert_object(node.card).is_instanceof(TextureRect)
		assert_str((node.card as TextureRect).texture.resource_path).is_equal(String(RoomBadge.BACK_ART[kind]))
		assert_int(node.card.get_child_count()).is_equal(0)
		assert_vector(node.card.size).is_equal(MapRoom.CARD)
		seen[kind] = true
	assert_int(seen.size()).is_equal(2)


func test_the_boss_is_marked_with_a_bigger_skull_and_crossbones() -> void:
	# Arrange
	var r := _run()
	var s := _screen(r)
	var boss: MapRoom = s.rooms[int(r.map["boss"])]
	var normal: MapRoom = s.rooms[r.reachable()[0]]
	# Assert: the icon everywhere the boss is marked (badge, legend, preview, track), and the badge bigger.
	assert_str(String(RoomBadge.KIND_ICON["boss"])).is_equal("skull-crossbones")
	assert_object(Gilt.icon("skull-crossbones")).is_not_null()
	var bb := boss.find_child("NodeBadge", true, false) as RoomBadge
	var nb := normal.find_child("NodeBadge", true, false) as RoomBadge
	assert_str(bb.icon_name).is_equal("skull-crossbones")
	assert_float(bb.size.x).is_greater(nb.size.x)
	assert_float(bb.size.x * bb.icon_k).is_greater(nb.size.x * nb.icon_k)
	var legend_icons := s.find_child("MapLegend", true, false).find_children("*", "", true, false) \
		.filter(func(n): return n is RoomBadge).map(func(b): return b.icon_name)
	assert_array(legend_icons).contains(["skull-crossbones"])
	assert_array(legend_icons).not_contains(["crown"])
	s._on_room_hovered(int(r.map["boss"]), true)
	var pv := s.preview as CampaignMapScreen.EncounterPreview
	assert_object(pv._icon.texture).is_same(Gilt.icon("skull-crossbones"))
	assert_float(pv._icon.custom_minimum_size.x).is_greater(CampaignMapScreen.PREVIEW_ICON)
	# The badge stays inside the boss room's space (no overlap with other rooms: room_rect).
	var rr := MapRoom.room_rect("boss", Vector2.ZERO)
	assert_float(rr.end.y).is_greater_equal(MapRoom.BOSS_CARD.y / 2.0 + MapRoom.BOSS_BADGE / 2.0)


func test_the_preview_stays_on_screen_for_every_room() -> void:
	var r := _run()
	var s := _screen(r)
	var stage := Rect2(Vector2.ZERO, s.stage.size)   # the window's shape since 18 Dec 2026 (#17)
	for room in r.map["rooms"]:
		s._on_room_hovered(int(room["id"]), true)
		var pv := s.preview as Control
		assert_bool(stage.encloses(Rect2(pv.position, pv.size))).override_failure_message("room %d: %s" % [room["id"], Rect2(pv.position, pv.size)]).is_true()
		assert_float(pv.size.x).is_equal(CampaignMapScreen.EncounterPreview.WIDTH)


## Owner, 9 Dec 2026, batch 4: elites a bit bigger than combats; elites and the boss outlined red on hover, ? rooms
## purple, combats in the usual pale gold.
func test_batch4_elite_cards_are_bigger_and_hover_colours_follow_the_kind() -> void:
	assert_float(MapRoom.ELITE_CARD.x).is_greater(MapRoom.CARD.x)
	assert_float(MapRoom.ELITE_CARD.x / MapRoom.ELITE_CARD.y).is_equal_approx(2.0 / 3.0, 0.01)
	assert_object(MapRoom.hover_line("elite")).is_equal(MapRoom.HOVER_DANGER)
	assert_object(MapRoom.hover_line("boss")).is_equal(MapRoom.HOVER_DANGER)
	assert_object(MapRoom.hover_line("unknown")).is_equal(MapRoom.HOVER_UNKNOWN)
	assert_object(MapRoom.hover_line("combat")).is_equal(MapRoom.HOVER_LINE)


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
	(s.rooms[fight] as MapRoom)._gui_input(ev)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(CardInspector.topmost()._card.get("id", -1))).is_equal(int(r.room(fight)["art"]))
	CardInspector.close_all()


# ---------------------------------------------------------------- owner feedback, 10 Dec 2026

## A new run (still in its draft, no deck) on its map.
func _new_run() -> CampaignRun:
	return CampaignRun.create(CODE)


## Releases the left button over `node` (a room is entered on release).
func _click(node: MapRoom) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	node._gui_input(ev)


func test_a_new_run_shows_the_draft_node_first_with_the_marker_on_it_and_every_room_locked() -> void:
	# Arrange
	var r := _new_run()
	# Act
	var s := _screen(r)
	# Assert: the Draft node at the start spot, the only room that can be entered, the marker standing on it.
	var d := s.draft_node
	assert_object(d).is_not_null()
	assert_str(d.name).is_equal("DraftRoom")
	assert_bool(d.reachable).is_true()
	assert_bool(d.visited).is_false()
	assert_object(d.position + d.size / 2.0).is_equal(s.room_centre(CampaignMapScreen.DRAFT_ID))
	assert_object(s.marker.position).is_equal(s.marker_spot(CampaignMapScreen.DRAFT_ID))
	for id in s.rooms:
		assert_bool((s.rooms[id] as MapRoom).reachable).override_failure_message("room %d open" % id).is_false()
	# Its card is the player's card back, with the draft's badge; the deck icon is there and works (batch b #26: it
	# opens the empty deck).
	assert_object((d.card as TextureRect).texture).is_same(CardBack.texture())
	assert_bool((s.find_child("DeckButton", true, false) as BaseButton).disabled).is_false()


func test_clicking_the_draft_node_asks_for_the_draft_and_first_floor_rooms_ask_for_nothing() -> void:
	# Arrange
	var r := _new_run()
	var s := _screen(r)
	var asked := {"draft": 0, "room": 0}
	s.draft_chosen.connect(func(): asked["draft"] += 1)
	s.room_chosen.connect(func(_id): asked["room"] += 1)
	# Act: a first-floor room first (locked), then the Draft node.
	_click(s.rooms[CampaignMap.floor_ids(r.map, 0)[0]])
	_click(s.draft_node)
	# Assert
	assert_int(asked["room"]).is_equal(0)
	assert_int(asked["draft"]).is_equal(1)


func test_once_drafted_the_draft_node_is_done_and_the_first_floor_opens() -> void:
	# Arrange: the run's deck drafted.
	var r := _run()
	# Act
	var s := _screen(r)
	# Assert
	assert_bool(s.draft_node.reachable).is_false()
	assert_bool(s.draft_node.visited).is_true()
	for id in CampaignMap.floor_ids(r.map, 0):
		assert_bool((s.rooms[id] as MapRoom).reachable).is_true()
	assert_bool((s.find_child("DeckButton", true, false) as BaseButton).disabled).is_false()


func test_the_draft_nodes_preview_counts_the_drafts_cards() -> void:
	var r := _new_run()
	var s := _screen(r)
	s.draft_node.set_hover(true)
	assert_bool(s.preview.visible).is_true()
	var texts := []
	for n in s.preview.find_children("*", "Label", true, false):
		texts.append(String((n as Label).text))
	assert_array(texts).contains(["DRAFT", "%d cards" % CampaignRun.draft_size(r.cfg)])
	s.draft_node.set_hover(false)


func test_the_maps_menu_opens_settings_over_the_map() -> void:
	# Arrange
	var s := _screen(_run())
	var dd := s._open_menu(s.find_child("MenuButton", true, false))
	# Act
	dd.chosen.emit("settings")
	# Assert: the cog's Settings section over the map, which blocks the map's panning while open.
	var host := s.menu_cog.section
	assert_object(host).is_not_null()
	assert_object(host.get_parent()).is_same(s)
	assert_object(host.panel.find_child("*", true, false)).is_not_null()
	assert_bool(s._modal_open()).is_true()
	host.free()


## The peek's top-right row, left to right: the way back, HP, gold, then the settings cog.
func _peek(back: String) -> CampaignMapScreen:
	var r := _run()
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = true
	s.peek_back = back
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	return s


func test_peek_puts_its_way_back_between_gold_and_deck_and_keeps_the_menu_top_right() -> void:
	for back in ["rewards", "draft"]:
		# Arrange / act
		var s := _peek(back)
		# Assert
		var row := s.find_child("RunStats", true, false) as HBoxContainer
		var names := row.get_children().map(func(c): return String(c.name))
		# Batch b #11: the way back between the gold and the deck (third in from the left).
		assert_array(names).is_equal(["StatHP", "StatGold", "RewardsButton", "DeckButton", "AppendixButton", "MenuButton"])
		# An icon, no text (owner, 10 Dec 2026): the gift for the rewards, the three cards for the draft (batch b #23).
		var btn := s.find_child("RewardsButton", true, false) as GiltIconButton
		assert_object(btn).is_not_null()
		assert_str(btn.icon_name).is_equal(RoomBadge.DRAFT_ICON if back == "draft" else "gift")
		# The cog opens Settings at once (no map menu while only viewing).
		s.menu_cog.pressed.emit()
		assert_object(s.menu_cog.section).is_not_null()
		assert_object(s.find_child("MapMenu", true, false)).is_null()
		s.menu_cog.section.free()
		# Nothing can be entered, the Draft node neither; the deck icon is there.
		assert_bool(s.draft_node.reachable).is_false()
		assert_object(s.find_child("DeckButton", true, false)).is_not_null()
		# The row ends at the HUD's right edge.
		await await_idle_frame()
		assert_float(row.position.x + row.size.x).is_equal_approx(CampaignMapScreen.PREVIEW_RIGHT, 0.5)
		s.queue_free()
		await await_idle_frame()


func test_the_map_art_has_transparent_torn_edges() -> void:
	# The parchment's corners are cut out (the original sat on a grey band), its middle is opaque.
	var img := (load(CampaignMapScreen.MAP_ART) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	assert_float(img.get_pixel(0, 0).a).is_less(0.05)
	assert_float(img.get_pixel(img.get_width() - 1, img.get_height() - 1).a).is_less(0.05)
	assert_float(img.get_pixel(img.get_width() / 2, img.get_height() / 2).a).is_greater(0.99)


## Owner, 10 Dec 2026: "if a player tries to click a map node/card before completing rewards it should bring up a toast
## saying 'finish picking your rewards first!'".
func test_clicking_a_next_room_while_viewing_from_the_rewards_shows_a_toast_and_enters_nothing() -> void:
	# Arrange: the map viewed from a room's rewards.
	var s := _peek("rewards")
	var asked := [0]
	s.room_chosen.connect(func(_id): asked[0] += 1)
	var id: int = s.run.reachable()[0]
	# Act
	_click(s.rooms[id])
	# Assert
	assert_int(asked[0]).is_equal(0)
	assert_bool(s.walking).is_false()
	assert_object(s.toast).is_not_null()
	assert_bool(s.toast.visible).is_true()
	assert_str(s.toast.text).is_equal("Finish picking your rewards first!")
	# Above the clicked card.
	var node: Control = s.rooms[id]
	assert_float(s.toast.position.y + s.toast.size.y).is_less_equal(s.layer.position.y + node.position.y + MapRoom.PAD)


# ---------------------------------------------------------------- the room just done

## A run standing on a fight just won, the next room to choose.
func _after_fight() -> CampaignMapScreen:
	var r := _run()
	var id := int(r.reachable()[0])
	r.visited.append(id)
	r.position = id
	r.just_done = id
	return _screen(r)


func _char_of(s: CampaignMapScreen) -> float:
	var node: MapRoom = s.rooms[s.run.position]
	return float(((node.card as CanvasItem).material as ShaderMaterial).get_shader_parameter("char_amt"))


## Clicking the next room while the last one still burns leaves the burn alone: the card chars once, from its first flame on,
## and takes its check when the burn is over.
func test_clicking_the_next_room_does_not_restart_the_burn() -> void:
	UIStyle.reduce_motion = false
	var s := _after_fight()
	await await_idle_frame()
	s._on_room_pressed(int(s.run.reachable()[0]))
	assert_float(_char_of(s)).is_equal(0.0)
	assert_str((s.rooms[s.run.position] as MapRoom).frame.mark).is_equal("gift")
	var was := 0.0
	var end := Time.get_ticks_msec() + 2700
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		assert_float(_char_of(s)).override_failure_message("the card un-chars: %.2f after %.2f" % [_char_of(s), was]).is_greater_equal(was)
		was = _char_of(s)
	assert_float(was).is_equal(1.0)
	assert_str((s.rooms[s.run.position] as MapRoom).frame.mark).is_equal("check")


## The same warning again stays its full time, counted from the second click.
func test_a_repeated_toast_stays_its_full_time() -> void:
	UIStyle.reduce_motion = true
	var s := _screen(_run())
	var t := s.show_toast(CampaignMapScreen.PEEK_TOAST)
	await get_tree().create_timer(1.4).timeout
	s.show_toast(CampaignMapScreen.PEEK_TOAST)
	await get_tree().create_timer(1.4).timeout
	assert_bool(t.visible).is_true()
	await get_tree().create_timer(1.2).timeout
	assert_bool(t.visible).is_false()
