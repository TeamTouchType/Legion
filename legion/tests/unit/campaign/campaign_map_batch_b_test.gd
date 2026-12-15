extends GdUnitTestSuite
## The campaign map, owner feedback of 10 Dec 2026 (batch b, group C2):
## #10 a rest's hover chips (Heal, Duplicate, Upgrade); #11 the peek's way back between gold and deck; #14 a ? or rest
## room flips to its done back (no burn); #15 a rest's orange hover, the boss's ring of fire; #17 tooltips on every bar
## icon; #22 hovering a room lights only the routes through it; #23 the draft's three-card icon; #26 the deck icon before
## the draft opens an empty deck; #27 rooms out of reach greyed like the rooms behind; #38 the burger menu icon.

const CODE := "LEGN2026"

var _rm := false


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_map_b"
	CampaignRun.delete_save()
	CardDB.ensure_loaded()
	_rm = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.reduce_motion = _rm
	CampaignRun.delete_save()


## A small map: floor 0 rooms 0 and 1, floor 1 rooms 2 and 3, floor 2 rooms 4 and 5, the boss 6.
## 0 -> 2; 1 -> 2, 3; 2 -> 4; 3 -> 4, 5; 4 -> 6; 5 -> 6.
func _small_map() -> Dictionary:
	var links := [[2], [2, 3], [4], [4, 5], [6], [6], []]
	var rooms := []
	for i in links.size():
		rooms.append({"id": i, "tier": mini(int(i / 2.0), 3), "lane": i % 2, "kind": "boss" if i == 6 else "combat", "links": links[i]})
	return {"rooms": rooms, "boss": 6, "tiers": 3}


func _run() -> CampaignRun:
	var r := CampaignRun.create(CODE)
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.state = "map"
	r.hp = 47
	r.gold = 128
	return r


## A run standing on a first-floor room from which some rooms can no longer be reached.
func _run_with_rooms_out_of_reach() -> CampaignRun:
	var r := _run()
	for id in CampaignMap.floor_ids(r.map, 0):
		var ahead := CampaignMap.ahead(r.map, id)
		if ahead.size() + CampaignMap.floor_ids(r.map, 0).size() < r.map["rooms"].size():
			r.position = id
			r.visited = [id]
			return r
	return r


func _screen(r: CampaignRun, peek: bool = false, back: String = "rewards") -> CampaignMapScreen:
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = peek
	s.peek_back = back
	s.size = CampaignMapScreen.STAGE
	add_child(s)
	return s


# ---------------------------------------------------------------- reachability (core)

func test_ahead_lists_every_room_reachable_from_a_room_and_every_room_from_the_start() -> void:
	var m := _small_map()
	assert_array(CampaignMap.ahead(m, 0).keys()).contains_exactly_in_any_order([2, 4, 6])
	assert_array(CampaignMap.ahead(m, 1).keys()).contains_exactly_in_any_order([2, 3, 4, 5, 6])
	assert_int(CampaignMap.ahead(m, -1).size()).is_equal(7)
	assert_array(CampaignMap.behind(m, 4).keys()).contains_exactly_in_any_order([0, 1, 2, 3])


func test_through_keeps_only_the_routes_from_the_player_to_the_boss_through_a_room() -> void:
	var m := _small_map()
	# From room 1 through room 3: 3's onward rooms, not room 2 (a route through 2 misses 3).
	assert_array(CampaignMap.through(m, 1, 3).keys()).contains_exactly_in_any_order([1, 3, 4, 5, 6])
	# Through room 4: both rooms that lead there, but not room 5.
	assert_array(CampaignMap.through(m, 1, 4).keys()).contains_exactly_in_any_order([1, 2, 3, 4, 6])
	# From the start through room 4: room 0 and room 1 both lead there.
	assert_array(CampaignMap.through(m, -1, 4).keys()).contains_exactly_in_any_order([-1, 0, 1, 2, 3, 4, 6])
	# A room out of reach (room 3 from room 0) lights nothing.
	assert_bool(CampaignMap.through(m, 0, 3).is_empty()).is_true()


func test_every_room_on_a_route_through_the_hovered_room_is_on_a_real_path() -> void:
	# On a generated map: every room `through` keeps lies on a link path from the player to the room or after it.
	var r := _run_with_rooms_out_of_reach()
	var live := CampaignMap.ahead(r.map, r.position)
	for via in live:
		var lit := CampaignMap.through(r.map, r.position, int(via))
		for id in lit:
			if int(id) == r.position or int(id) == int(via):
				continue
			var before := CampaignMap.ahead(r.map, int(id)).has(int(via))
			var after := CampaignMap.ahead(r.map, int(via)).has(int(id))
			assert_bool(before or after).override_failure_message("room %d via %d" % [id, via]).is_true()
			assert_bool(live.has(id)).is_true()


# ---------------------------------------------------------------- #27 / #22 the grey

func test_rooms_out_of_reach_are_greyed_like_the_rooms_behind() -> void:
	# Arrange
	var r := _run_with_rooms_out_of_reach()
	# Act
	var s := _screen(r)
	# Assert: a room ahead that cannot be reached any more is greyed exactly like one left behind; reachable rooms not.
	var live := s.live_rooms()
	var greyed := 0
	for id in s.rooms:
		var node: CampaignMapScreen.MapRoom = s.rooms[id]
		if id in r.visited:
			assert_float(node.modulate.a).is_equal(1.0)
		elif not live.has(id):
			assert_bool(s.out_of_reach(id)).is_true()
			assert_float(node.modulate.a).override_failure_message("room %d" % id).is_equal_approx(CampaignMapScreen.GREY_A, 0.001)
			if int(r.room(id)["tier"]) > int(r.room(r.position)["tier"]):
				greyed += 1
		else:
			assert_float(node.modulate.a).is_equal(1.0)
	assert_int(greyed).is_greater(0)
	# Their threads fade like the threads behind.
	for room in r.map["rooms"]:
		for to in room["links"]:
			var fade := s.thread_fade(int(room["id"]), int(to), false)
			assert_float(fade).is_equal(1.0 if (s.out_of_reach(int(room["id"])) or s.out_of_reach(int(to))) else 0.0)


func test_hovering_a_room_greys_every_room_off_the_routes_through_it_in_the_same_style() -> void:
	# Arrange: the run on the map's start (every room ahead), motion off so the grey lands at once.
	UIStyle.reduce_motion = true
	var r := _run()
	var s := _screen(r)
	var floor2 := CampaignMap.floor_ids(r.map, 2)
	var via: int = floor2[0]
	# Act
	(s.rooms[via] as CampaignMapScreen.MapRoom).set_hover(true)
	# Assert
	var lit := CampaignMap.through(r.map, r.position, via)
	assert_int(s.focus_id).is_equal(via)
	var off := 0
	for id in s.rooms:
		var node: CampaignMapScreen.MapRoom = s.rooms[id]
		var want := 1.0 if lit.has(id) else CampaignMapScreen.GREY_A
		assert_float(node.modulate.a).override_failure_message("room %d" % id).is_equal_approx(want, 0.001)
		if not lit.has(id):
			off += 1
	assert_int(off).is_greater(0)
	# A thread with an end off the routes is faded; one between two lit rooms is not.
	for room in r.map["rooms"]:
		for to in room["links"]:
			var both: bool = lit.has(int(room["id"])) and lit.has(int(to))
			assert_float(s.thread_fade(int(room["id"]), int(to), false)).is_equal(0.0 if both else 1.0)
	# The hover leaves: every route is lit again.
	(s.rooms[via] as CampaignMapScreen.MapRoom).set_hover(false)
	assert_int(s.focus_id).is_equal(-2)
	for id in s.rooms:
		assert_float((s.rooms[id] as CampaignMapScreen.MapRoom).modulate.a).is_equal(1.0)


func test_the_hover_grey_eases_in() -> void:
	# Arrange
	UIStyle.reduce_motion = false
	var r := _run()
	var s := _screen(r)
	var via: int = CampaignMap.floor_ids(r.map, 2)[0]
	var lit := CampaignMap.through(r.map, r.position, via)
	var off: int = -1
	for id in s.rooms:
		if not lit.has(id):
			off = id
			break
	# Act
	(s.rooms[via] as CampaignMapScreen.MapRoom).set_hover(true)
	# Assert: not at once, there after FOCUS_S.
	var node: CampaignMapScreen.MapRoom = s.rooms[off]
	assert_float(node.dim).is_less(1.0)
	await await_millis(int(CampaignMapScreen.FOCUS_S * 1000.0) + 250)
	assert_float(node.dim).is_equal(1.0)
	(s.rooms[via] as CampaignMapScreen.MapRoom).set_hover(false)


# ---------------------------------------------------------------- #11 / #17 / #38 the bar

func test_the_map_bar_icons_have_tooltips_and_the_menu_is_a_burger() -> void:
	var s := _screen(_run())
	var bar := s.find_child("MapTopBar", true, false) as GiltTopBar
	var tips := {}
	for c in bar.right_box.get_children():
		tips[String(c.name)] = String((c as Control).tooltip_text)
		assert_int((c as Control).mouse_filter).override_failure_message(c.name).is_not_equal(Control.MOUSE_FILTER_IGNORE)
	assert_dict(tips).is_equal({"StatHP": "Health", "StatGold": "Gold", "DeckButton": "Deck", "AppendixButton": "Appendix",
		"MenuButton": "Menu"})
	assert_str(s.menu_cog.icon_name).is_equal("menu")
	var track := s.find_child("FloorTrack", true, false) as Control
	assert_str(track.tooltip_text).is_not_empty()


func test_the_peek_bar_puts_the_way_back_third_from_the_left_with_a_tooltip() -> void:
	for back in ["rewards", "draft"]:
		var s := _screen(_run(), true, back)
		var row := s.find_child("RunStats", true, false) as HBoxContainer
		var names := row.get_children().map(func(c): return String(c.name))
		assert_int(names.find("RewardsButton")).is_equal(2)
		assert_int(names.find("RewardsButton")).is_equal(names.find("DeckButton") - 1)
		var btn := s.find_child("RewardsButton", true, false) as GiltIconButton
		assert_str(btn.tooltip_text).is_equal("Draft" if back == "draft" else "Rewards")
		s.queue_free()
		await await_idle_frame()


# ---------------------------------------------------------------- #23 the draft's icon

func test_the_draft_node_and_the_peeks_way_back_show_the_three_cards() -> void:
	assert_object(Gilt.icon(CampaignMapScreen.DRAFT_ICON)).is_not_null()
	assert_str(String(CampaignMapScreen.KIND_ICON["draft"])).is_equal(CampaignMapScreen.DRAFT_ICON)
	var r := CampaignRun.create(CODE)
	var s := _screen(r)
	var badge := s.draft_node.find_child("NodeBadge", true, false) as CampaignMapScreen.Badge
	assert_str(badge.icon_name).is_equal("cards-fan")


# ---------------------------------------------------------------- #26 the empty deck

func test_the_deck_icon_before_the_draft_opens_an_empty_deck_with_a_way_to_the_draft() -> void:
	# Arrange: a new run (no deck), standing on its Draft node.
	var r := CampaignRun.create(CODE)
	var s := _screen(r)
	var asked := [0]
	s.draft_chosen.connect(func(): asked[0] += 1)
	var btn := s.find_child("DeckButton", true, false) as GiltIconButton
	assert_bool(btn.disabled).is_false()
	assert_float(btn.modulate.a).is_equal(1.0)
	# Act
	btn.pressed.emit()
	# Assert: the deck modal with the empty state, no cards; its Draft button goes to the draft.
	var modal := s.find_child("DeckModal", false, false) as GiltModal
	assert_object(modal).is_not_null()
	assert_object(modal.find_child("EmptyState", true, false)).is_not_null()
	assert_int(modal.find_children("*", "CardWidget", true, false).size()).is_equal(0)
	var go := modal.find_children("*", "GiltButton", true, false).filter(func(b): return String((b as GiltButton).text) == "Draft cards")
	assert_int(go.size()).is_equal(1)
	(go[0] as GiltButton).pressed.emit()
	assert_int(asked[0]).is_equal(1)


# ---------------------------------------------------------------- #14 the done backs

func test_visited_unknown_and_rest_rooms_show_their_done_backs_in_full_colour() -> void:
	# Arrange: a ? and a rest room marked visited.
	var r := _run()
	var picked := {}
	for room in r.map["rooms"]:
		var k := String(room["kind"])
		if k in ["unknown", "rest"] and not picked.has(k):
			picked[k] = int(room["id"])
	assert_int(picked.size()).is_equal(2)
	r.visited = picked.values()
	# Act
	var s := _screen(r)
	# Assert
	for k in picked:
		var node: CampaignMapScreen.MapRoom = s.rooms[picked[k]]
		assert_str((node.card as TextureRect).texture.resource_path).is_equal(String(CampaignMapScreen.DONE_ART[k]))
		var mat := (node.card as CanvasItem).material as ShaderMaterial
		assert_float(float(mat.get_shader_parameter("char_amt"))).is_equal(0.0)


func test_leaving_a_rest_flips_its_card_instead_of_burning_it() -> void:
	# Arrange: the run back from a rest room (just done).
	UIStyle.reduce_motion = false
	var r := _run()
	var rest := -1
	for room in r.map["rooms"]:
		if String(room["kind"]) == "rest":
			rest = int(room["id"])
			break
	r.visited = [rest]
	r.position = rest
	r.just_done = rest
	var s := _screen(r)
	var node: CampaignMapScreen.MapRoom = s.rooms[rest]
	assert_str((node.card as TextureRect).texture.resource_path).is_equal(String(CampaignMapScreen.BACK_ART["rest"]))
	# Act: the flip starts BURN_DELAY after the map shows and turns the card edge-on at its middle.
	await await_millis(int((CampaignMapScreen.BURN_DELAY + CampaignMapScreen.FLIP_S * 0.25) * 1000.0) + 60)
	assert_bool(node.flipping).is_true()
	assert_float(node.tilt.scale.x).is_less(1.0)
	await await_millis(int(CampaignMapScreen.FLIP_S * 1000.0) + 200)
	# Assert: the done back, no embers or char (no burn), the card back to its size.
	assert_bool(node.visited).is_true()
	assert_str((node.card as TextureRect).texture.resource_path).is_equal(String(CampaignMapScreen.DONE_ART["rest"]))
	assert_object(node.find_child("Embers", true, false)).is_null()
	var mat := (node.card as CanvasItem).material as ShaderMaterial
	var burn = mat.get_shader_parameter("burn")   # never set: the burn never ran
	assert_bool(burn == null or is_zero_approx(float(burn))).is_true()
	assert_float(float(mat.get_shader_parameter("char_amt"))).is_equal(0.0)
	assert_object(node.tilt.scale).is_equal(Vector2.ONE)
	assert_int(r.just_done).is_equal(-1)


func test_a_fight_room_still_burns() -> void:
	UIStyle.reduce_motion = false
	var r := _run()
	var id: int = CampaignMap.floor_ids(r.map, 0)[0]
	r.visited = [id]
	r.position = id
	r.just_done = id
	var s := _screen(r)
	var node: CampaignMapScreen.MapRoom = s.rooms[id]
	await await_millis(int(CampaignMapScreen.BURN_DELAY * 1000.0) + 200)
	assert_object(node.find_child("Embers", true, false)).is_not_null()
	assert_bool(node.flipping).is_false()


# ---------------------------------------------------------------- #10 / #15 hover

func test_a_rests_preview_offers_heal_duplicate_and_upgrade() -> void:
	var r := _run()
	var s := _screen(r)
	var rest := -1
	for room in r.map["rooms"]:
		if String(room["kind"]) == "rest":
			rest = int(room["id"])
			break
	(s.preview as CampaignMapScreen.EncounterPreview).show_room(r, rest)
	var texts := []
	for l in s.preview.find_child("Chips", true, false).find_children("*", "Label", true, false):
		texts.append(String((l as Label).text))
	assert_array(texts).contains_exactly(["Heal", "Duplicate", "Upgrade"])
	# The chips stay inside the panel's width.
	await await_idle_frame()
	assert_float(s.preview.size.x).is_equal(CampaignMapScreen.EncounterPreview.WIDTH)


func test_a_rests_hover_is_orange_and_the_boss_has_a_ring_of_fire() -> void:
	assert_object(CampaignMapScreen.hover_line("rest")).is_equal(CampaignMapScreen.HOVER_REST)
	UIStyle.reduce_motion = true
	var r := _run()
	var s := _screen(r)
	var boss: CampaignMapScreen.MapRoom = s.rooms[int(r.map["boss"])]
	assert_object(boss.fire).is_not_null()
	assert_bool(boss.fire.visible).is_false()
	boss.set_hover(true)
	assert_bool(boss.fire.visible).is_true()
	var mat := boss.fire.material as ShaderMaterial
	assert_float(float(mat.get_shader_parameter("intensity"))).is_equal(1.0)
	# Reduced motion: the flames hold still.
	assert_float(float(mat.get_shader_parameter("animate"))).is_equal(0.0)
	boss.set_hover(false)
	assert_bool(boss.fire.visible).is_false()
	# Only the boss has one.
	for id in s.rooms:
		if id != int(r.map["boss"]):
			assert_object((s.rooms[id] as CampaignMapScreen.MapRoom).fire).is_null()


# ---------------------------------------------------------------- #51 the coin preview

func test_the_gold_preview_waits_before_clearing_and_a_new_hover_keeps_it() -> void:
	var p: GoldPurse = auto_free(GoldPurse.new())
	add_child(p)
	p.left = 500
	p.spend = 100
	# The pointer leaves the row: the preview stays a moment.
	p.release_spend()
	assert_int(p.spend).is_equal(100)
	assert_bool((p.find_child("After", true, false) as Control).visible).is_true()
	# The next row is hovered within the hold: its cost shows, the earlier release does nothing.
	await await_millis(int(GoldPurse.HOLD_S * 500.0))
	p.spend = 200
	await await_millis(int(GoldPurse.HOLD_S * 1000.0) + 100)
	assert_int(p.spend).is_equal(200)
	# Left again with nothing hovered: cleared after the hold.
	p.release_spend()
	await await_millis(int(GoldPurse.HOLD_S * 1000.0) + 100)
	assert_int(p.spend).is_equal(0)
	assert_bool((p.find_child("After", true, false) as Control).visible).is_false()


# ---------------------------------------------------------------- #38 the series pages' menu

func test_the_series_pages_menu_button_is_a_burger_with_a_tooltip() -> void:
	var page: SeriesPage = auto_free(SeriesPage.new())
	assert_str(page.cog.icon_name).is_equal("menu")
	assert_str(page.cog.tooltip_text).is_equal("Menu")


func test_the_draft_icon_is_drawn_larger_than_the_other_room_glyphs() -> void:
	# Owner, 11 Dec 2026: "the draft icon in the campaign menu is a bit small it should be bigger" (the fan of three cards
	# fills only half its height, so at the shared size it read smaller than its neighbours).
	assert_float(CampaignMapScreen.kind_icon_k(CampaignMapScreen.DRAFT_KIND)).is_greater(CampaignMapScreen.KIND_ICON_K)
	assert_float(CampaignMapScreen.kind_icon_k("combat")).is_equal(CampaignMapScreen.KIND_ICON_K)
	assert_float(CampaignMapScreen.kind_icon_k("boss")).is_equal(CampaignMapScreen.BOSS_ICON_K)
	assert_float(CampaignMapScreen.DRAFT_BUTTON_PX).is_greater(SeriesPage.COG_PX)
