extends GdUnitTestSuite
## The campaign map, owner feedback of 18 Dec 2026: #3 the Draft card returns to a draft in progress; #5 / #13 the draft
## and present icons wear the other icons' weight and colour; #11 / #12 the room whose rewards are still being picked
## shows a present, unburnt, and leads back to them; #16 the legend tight to the bottom left; #17 the map fills a wide
## window.

const CODE := "LEGN1218"
## Canvas sizes of 1600 x 1000, 1920 x 1080, 2560 x 1080, 3440 x 1440, a 32:9 window and a 4:3 one.
const CANVASES := [Vector2(1600, 1000), Vector2(1778, 1000), Vector2(2370, 1000), Vector2(2389, 1000), Vector2(3556, 1000),
	Vector2(1600, 1200)]

var _rm := false


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_1218"
	CampaignRun.delete_save()
	CardDB.ensure_loaded()
	_rm = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.reduce_motion = _rm
	CampaignRun.delete_save()


func _run() -> CampaignRun:
	var r := CampaignRun.create(CODE)
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.state = "map"
	return r


func _screen(r: CampaignRun, peek: bool = false, back: String = "rewards", sz: Vector2 = CampaignMapScreen.STAGE) -> CampaignMapScreen:
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = peek
	s.peek_back = back
	_show(s, sz)
	return s


## Shows `s` in a window of `sz` (a screen is anchored to its whole parent).
func _show(s: Control, sz: Vector2) -> void:
	s.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	s.size = sz
	add_child(s)


## A run standing on its first room with that room's rewards still open, viewed as Main's peek shows it.
func _rewards_peek(kind: String = "combat", sz: Vector2 = CampaignMapScreen.STAGE) -> CampaignMapScreen:
	var r := _run()
	var id: int = r.reachable()[0]
	r.map["rooms"][id]["kind"] = kind
	r.position = id
	r.visited = [id]
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = true
	s.peek_back = "rewards"
	s.open_room = id
	_show(s, sz)
	return s


func _release(node: CampaignMapScreen.MapRoom) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	node._gui_input(ev)


func _char_amt(node: CampaignMapScreen.MapRoom) -> float:
	var v = ((node.card as CanvasItem).material as ShaderMaterial).get_shader_parameter("char_amt")
	return float(v) if v != null else 0.0


# ---------------------------------------------------------------- #3 the Draft card

func test_the_draft_card_returns_to_the_draft_in_progress() -> void:
	var s := _screen(CampaignRun.create(CODE), true, "draft")
	var back := [0]
	var opened := [0]
	s.peek_closed.connect(func(): back[0] += 1)
	s.draft_chosen.connect(func(): opened[0] += 1)
	_release(s.draft_node)
	# Back to the draft under the map, not a new one.
	assert_int(back[0]).is_equal(1)
	assert_int(opened[0]).is_equal(0)
	assert_int(s.draft_node.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)


func test_a_drag_that_ends_on_the_draft_card_stays_on_the_map() -> void:
	var s := _screen(CampaignRun.create(CODE), true, "draft")
	var back := [0]
	s.peek_closed.connect(func(): back[0] += 1)
	s.dragged = true
	_release(s.draft_node)
	assert_int(back[0]).is_equal(0)


func test_the_draft_card_is_closed_once_the_draft_is_done() -> void:
	var s := _rewards_peek()
	var back := [0]
	s.peek_closed.connect(func(): back[0] += 1)
	_release(s.draft_node)
	assert_int(back[0]).is_equal(0)
	assert_int(s.draft_node.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)


# ---------------------------------------------------------------- #11 / #12 the room with rewards still open

func test_the_room_with_open_rewards_shows_the_present_unburnt() -> void:
	for kind in ["combat", "elite"]:
		var s := _rewards_peek(kind)
		var node: CampaignMapScreen.MapRoom = s.rooms[s.open_room]
		assert_str(node.frame.mark).override_failure_message(kind).is_equal("gift")
		assert_float(_char_amt(node)).override_failure_message(kind).is_equal(0.0)
		assert_bool(node.visited).is_false()
		# Full colour: not greyed as a room out of reach.
		assert_float(node.dim).is_equal(0.0)
		s.queue_free()
		await await_idle_frame()


func test_a_rest_still_open_keeps_its_own_back_under_the_present() -> void:
	var s := _rewards_peek("rest")
	var node: CampaignMapScreen.MapRoom = s.rooms[s.open_room]
	assert_str(node.frame.mark).is_equal("gift")
	assert_object((node.card as TextureRect).texture).is_same(node.back_tex)


func test_clicking_the_present_card_returns_to_the_rewards() -> void:
	var s := _rewards_peek()
	var back := [0]
	var entered := [0]
	s.peek_closed.connect(func(): back[0] += 1)
	s.room_chosen.connect(func(_id): entered[0] += 1)
	var node: CampaignMapScreen.MapRoom = s.rooms[s.open_room]
	_release(node)
	assert_int(back[0]).is_equal(1)
	assert_int(entered[0]).is_equal(0)
	assert_int(node.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)


func test_the_other_rooms_done_keep_the_check_beside_the_present() -> void:
	var r := _run()
	var a: int = r.reachable()[0]
	r.position = a
	r.visited = [a]
	var b: int = r.reachable()[0]
	r.position = b
	r.visited = [a, b]
	var s: CampaignMapScreen = auto_free(CampaignMapScreen.new(r))
	s.peek = true
	s.open_room = b
	_show(s, CampaignMapScreen.STAGE)
	assert_str((s.rooms[a] as CampaignMapScreen.MapRoom).frame.mark).is_equal("check")
	assert_str((s.rooms[b] as CampaignMapScreen.MapRoom).frame.mark).is_equal("gift")


func test_once_the_rewards_are_done_the_room_burns_then_gets_the_check() -> void:
	# Arrange: the map as it opens after the rewards (or from the menu, after Save and leave): just_done set.
	UIStyle.reduce_motion = true   # the burn at once
	var r := _run()
	var id: int = r.reachable()[0]
	r.map["rooms"][id]["kind"] = "combat"
	r.current = id
	r._arrive(id)
	var s := _screen(r)
	var node: CampaignMapScreen.MapRoom = s.rooms[id]
	# Before the burn: the present, unburnt, and not a way back (nothing is left to pick).
	assert_str(node.frame.mark).is_equal("gift")
	assert_bool(node.leads_back).is_false()
	assert_float(_char_amt(node)).is_equal(0.0)
	# Act: the deferred burn.
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_str(node.frame.mark).is_equal("check")
	assert_float(_char_amt(node)).is_equal(1.0)
	assert_int(r.just_done).is_equal(-1)


# ---------------------------------------------------------------- #5 / #13 the icons

func test_the_way_back_wears_the_other_bar_icons_colour() -> void:
	for back in ["draft", "rewards"]:
		var s := _screen(_run(), true, back)
		var btn := s.find_child("RewardsButton", true, false) as GiltIconButton
		for nm in ["DeckButton", "AppendixButton", "MenuButton"]:
			var other := s.find_child(nm, true, false) as GiltIconButton
			assert_object(btn.color).override_failure_message("%s vs %s" % [back, nm]).is_equal(other.color)
			assert_object(btn.color_hover).is_equal(other.color_hover)
		s.queue_free()
		await await_idle_frame()


func test_the_present_and_the_check_on_a_card_share_the_bar_icons_colour() -> void:
	var s := _screen(_run())
	var deck := s.find_child("DeckButton", true, false) as GiltIconButton
	assert_object(CampaignMapScreen.MARK_COL).is_equal(deck.color)


func test_the_draft_icons_lines_are_as_thin_as_its_neighbours() -> void:
	# The line drawn on the bar, in px: the SVG's stroke (its 24 unit box) at the button's size. The neighbours'
	# lines measure 1.54 px (menu), 1.60 px (deck) and 1.72 px (book) at their 20 px; the fan's were 2.25 px.
	var svg := FileAccess.get_file_as_string("res://assets/icons/gilt/cards-fan.svg")
	var re := RegEx.create_from_string("stroke-width=\"([0-9.]+)\"")
	var m := re.search(svg)
	assert_object(m).is_not_null()
	var line := float(m.get_string(1)) / 24.0 * CampaignMapScreen.DRAFT_BUTTON_PX
	assert_float(line).is_between(1.5, 1.75)


# ---------------------------------------------------------------- #16 the legend

func test_the_legend_sits_tight_to_the_bottom_left_at_every_shape() -> void:
	for sz in CANVASES:
		var s := _screen(_run(), false, "rewards", sz)
		await await_idle_frame()
		var r := (s.find_child("MapLegend", true, false) as Control).get_global_rect()
		var why := "%s: %s" % [sz, r]
		assert_float(r.position.x).override_failure_message(why).is_between(8.0, 24.0)
		assert_float(sz.y - r.end.y).override_failure_message(why).is_between(8.0, 24.0)
		s.queue_free()
		await await_idle_frame()


# ---------------------------------------------------------------- #17 the width

func test_the_map_and_its_bar_fill_the_window_at_every_shape() -> void:
	for sz in CANVASES:
		var s := _screen(_run(), false, "rewards", sz)
		await await_idle_frame()
		var why := str(sz)
		var bar := s.top_bar.get_global_rect()
		assert_vector(bar.position).override_failure_message(why).is_equal_approx(Vector2.ZERO, Vector2(1, 1))
		assert_float(bar.end.x).override_failure_message(why).is_equal_approx(sz.x, 1.0)
		# The clipped stage (the map and its threads) is the whole window: no border left or right.
		var st := s.stage.get_global_rect()
		assert_vector(st.position).override_failure_message(why).is_equal_approx(Vector2.ZERO, Vector2(1, 1))
		assert_vector(st.size).override_failure_message(why).is_equal_approx(sz, Vector2(1, 1))
		# Panned to either end the map still covers the window (centred when the window is wider than the map).
		for dx in [99999.0, -99999.0]:
			s.pan_by(dx)
			if s.map_w >= sz.x:
				assert_float(s.layer.position.x).override_failure_message(why).is_less_equal(0.5)
				assert_float(s.layer.position.x + s.map_w).override_failure_message(why).is_greater_equal(sz.x - 0.5)
			else:
				assert_float(s.layer.position.x).override_failure_message(why).is_equal_approx((sz.x - s.map_w) / 2.0, 1.0)
		s.queue_free()
		await await_idle_frame()


func test_the_map_follows_a_window_that_changes_shape() -> void:
	var s := _screen(_run())
	await await_idle_frame()
	s.pan_by(-99999.0)   # the boss's end
	s.size = Vector2(2389, 1000)
	await await_idle_frame()
	assert_float(s.top_bar.size.x).is_equal_approx(2389.0, 1.0)
	assert_float(s.layer.position.x + s.map_w).is_equal_approx(2389.0, 1.0)


func test_a_hovered_rooms_preview_stays_at_the_bottom_right_of_a_wide_window() -> void:
	var s := _screen(_run(), false, "rewards", Vector2(2389, 1000))
	await await_idle_frame()
	(s.rooms[s.run.reachable()[0]] as CampaignMapScreen.MapRoom).set_hover(true)
	var r := s.preview.get_global_rect()
	var menu := s.menu_cog.get_global_rect()
	assert_bool(s.preview.visible).is_true()
	assert_float(r.end.x).is_equal_approx(menu.end.x, 1.0)
	assert_float(r.end.x).is_equal_approx(2389.0 - 48.0, 1.0)


func test_a_question_room_just_done_shows_no_present_before_it_flips() -> void:
	var r := _run()
	var id: int = r.reachable()[0]
	r.map["rooms"][id]["kind"] = "unknown"
	r.current = id
	r._arrive(id)
	var s := _screen(r)
	assert_str((s.rooms[id] as CampaignMapScreen.MapRoom).frame.mark).is_equal("")
