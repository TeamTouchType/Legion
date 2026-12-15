extends GdUnitTestSuite
## Owner, 14 Dec 2026 (#30): "In the run history screen, when you hover over a room on the path taken section it should
## show a tooltip of the card that was on the map for that room". A campaign record keeps the card each room of its path
## showed on the map (RunHistory "arts"); old records (none) stay valid and simply show no card; the Path taken strip
## gives each room a hover card.

const PATH := "user://test_run_history_room_cards.json"

var _old_path := ""


func before_test() -> void:
	_old_path = RunHistory.PATH
	RunHistory.PATH = PATH
	RunHistory.clear()
	CampaignRun.delete_save()
	CardDB.ensure_loaded()


func after_test() -> void:
	RunHistory.clear()
	RunHistory.PATH = _old_path
	RunHistory.forget()
	CampaignRun.delete_save()


## A run with a deck that has cleared `n` floors (one room per floor along its links).
func _run(n: int) -> CampaignRun:
	var run := CampaignRun.create("ROOMCARD")
	run.deck = [35, 18, 13, 1, 2, 3]
	run.state = "map"
	var at := -1
	for i in n:
		var next: Array = CampaignMap.floor_ids(run.map, 0) if at == -1 else (run.room(at)["links"] as Array)
		at = int(next[0])
		run.visited.append(at)
	run.position = at
	return run


# ------------------------------------------------------------------ the record

func test_a_campaign_record_keeps_each_rooms_map_card() -> void:
	# Arrange
	var run := _run(6)
	# Act
	var r := RunHistory.campaign_record(run, "abandoned")
	# Assert: one card per room of the path; a fight's is its map card, a ? or rest room's -1.
	var arts: Array = r["arts"]
	assert_int(arts.size()).is_equal((r["path"] as Array).size())
	var fights := 0
	for i in run.visited.size():
		var room := run.room(int(run.visited[i]))
		if String(room["kind"]) in ["unknown", "rest"]:
			assert_int(int(arts[i])).is_equal(-1)
		else:
			fights += 1
			assert_int(int(arts[i])).is_equal(int(room["art"]))
			assert_int(int(arts[i])).is_greater(0)
	assert_int(fights).is_greater(0)


func test_a_defeat_keeps_the_card_of_the_room_it_was_lost_in() -> void:
	var run := _run(3)
	var lost_in := int((run.room(run.position)["links"] as Array)[0])
	run.current = lost_in
	run.state = "lost"
	var r := RunHistory.campaign_record(run, "defeat")
	assert_int((r["arts"] as Array).size()).is_equal((r["path"] as Array).size())
	assert_int(int((r["arts"] as Array).back())).is_equal(RunHistory.room_art(run, lost_in))


func test_the_room_cards_survive_a_save_and_reload() -> void:
	var r := RunHistory.campaign_record(_run(5), "abandoned")
	assert_bool(RunHistory.add(r)).is_true()
	RunHistory.forget()
	var back: Dictionary = RunHistory.runs()[0]
	assert_array(back["arts"]).is_equal(r["arts"])


func test_an_old_record_without_room_cards_stays_valid_with_none() -> void:
	# A record from before 14 Dec 2026 (and the cloud copy of one) has no "arts".
	var old := HistoryFixtures.campaign("victory", 0)
	old.erase("arts")
	var clean := RunHistory._record(old)
	assert_dict(clean).is_not_empty()
	assert_array(clean["arts"]).is_empty()
	assert_array(clean["path"]).is_equal(old["path"])


func test_room_cards_that_do_not_match_the_path_are_dropped() -> void:
	var r := HistoryFixtures.campaign("defeat", 2)
	r["arts"] = [35, 13]   # too few for the path
	assert_array(RunHistory._record(r)["arts"]).is_empty()
	r["arts"] = (r["path"] as Array).map(func(_k): return "x")   # garbage: no card, but the right length
	var clean: Array = RunHistory._record(r)["arts"]
	assert_int(clean.size()).is_equal((r["path"] as Array).size())
	for a in clean:
		assert_int(int(a)).is_equal(-1)


func test_a_cloud_copy_without_room_cards_never_replaces_the_one_with_them() -> void:
	# The same run (same id and time) copied by an older build that dropped the cards.
	var mine := RunHistory._record(HistoryFixtures.campaign("victory", 0))
	var theirs := mine.duplicate(true)
	theirs["arts"] = []
	assert_bool(RunHistory._newer(mine, theirs)).is_true()
	assert_bool(RunHistory._newer(theirs, mine)).is_false()


# ------------------------------------------------------------------ the Path taken hover cards

func _strip(r: Dictionary) -> HistoryParts.PathStrip:
	var s: HistoryParts.PathStrip = auto_free(HistoryParts.PathStrip.new(r["path"], int(r["floors"]),
		String(r["result"]) == "defeat", r.get("arts", [])))
	s.size = Vector2(900, 70)
	add_child(s)
	return s


func test_every_room_on_the_path_shows_its_map_card_on_hover() -> void:
	# Arrange
	var r := HistoryFixtures.campaign("victory", 0)
	var s := _strip(r)
	await await_idle_frame()
	# Assert: one hover area per room, over its badge.
	for i in (r["path"] as Array).size():
		var tip := s.get_node_or_null("Tip%d" % i) as HistoryParts.RoomTip
		assert_object(tip).override_failure_message("room %d" % i).is_not_null()
		var badge := s.get_node("Node%d" % i) as Control
		assert_vector(tip.position).is_equal(badge.position)
		assert_vector(tip.size).is_equal(badge.size)
		assert_int(tip.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
		assert_str(tip.tooltip_text).is_not_empty()
		# Act: its tooltip.
		var card: Control = auto_free(tip._make_custom_tooltip(tip.tooltip_text))
		# A fight: the card face of the map's card; a ? or rest room: its own card back.
		var art := int(r["arts"][i])
		if art > 0:
			assert_object(card).is_instanceof(CardWidget)
			assert_int(int((card as CardWidget).view["id"])).is_equal(art)
		else:
			assert_object(card).is_instanceof(TextureRect)
			assert_object((card as TextureRect).texture).is_not_null()
		assert_vector(card.size).is_equal(HistoryParts.RoomTip.CARD)


func test_an_old_record_shows_no_hover_cards() -> void:
	var r := HistoryFixtures.campaign("victory", 0)
	r.erase("arts")
	var s := _strip(r)
	await await_idle_frame()
	assert_int(s.find_children("Tip*", "", false, false).size()).is_equal(0)
	# The badges are still all there.
	assert_object(s.get_node_or_null("Node0")).is_not_null()


func test_hovering_a_room_swells_its_badge_and_leaving_settles_it() -> void:
	UIStyle.reduce_motion = true
	var r := HistoryFixtures.campaign("victory", 0)
	var s := _strip(r)
	await await_idle_frame()
	var tip := s.get_node("Tip0") as HistoryParts.RoomTip
	tip.mouse_entered.emit()
	assert_vector(tip.badge.scale).is_equal(Vector2.ONE * HistoryParts.RoomTip.GROW)
	tip.mouse_exited.emit()
	assert_vector(tip.badge.scale).is_equal(Vector2.ONE)
	UIStyle.reduce_motion = false


func test_the_history_detail_passes_the_room_cards_to_its_path() -> void:
	var d: HistoryDetail = auto_free(HistoryDetail.new(HistoryFixtures.campaign("victory", 0)))
	var strip := d.find_child("PathTaken", true, false) as HistoryParts.PathStrip
	assert_array(strip.arts).is_equal(HistoryFixtures.campaign("victory", 0)["arts"])
