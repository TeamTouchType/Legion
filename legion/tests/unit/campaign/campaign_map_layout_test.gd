extends GdUnitTestSuite
## The campaign map's layout on screen (owner, 9 Dec 2026; MapLayout): floors further apart, each floor laid out for
## short threads, then a small nudge from the run's seed. After the nudge no two rooms overlap and no two threads
## cross, and the same seed always gives the same positions.

const SEEDS := 60


func _cfg() -> Dictionary:
	return CampaignRun.settings()["map"]


func _map(sd: int) -> Dictionary:
	return CampaignMap.generate(sd, _cfg(), Series.load_starters())


## Every thread as [from, to] (the start is -1), grouped by the floor it leaves (-1: the start's).
func _edges(m: Dictionary) -> Dictionary:
	var out := {-1: []}
	for id in CampaignMap.floor_ids(m, 0):
		out[-1].append([-1, id])
	for r in m["rooms"]:
		var t := int(r["tier"])
		if not out.has(t):
			out[t] = []
		for to in r["links"]:
			out[t].append([int(r["id"]), int(to)])
	return out


static func _segments_cross(p1: Vector2, p2: Vector2, q1: Vector2, q2: Vector2) -> bool:
	var d1 := (p2 - p1).cross(q1 - p1)
	var d2 := (p2 - p1).cross(q2 - p1)
	var d3 := (q2 - q1).cross(p1 - q1)
	var d4 := (q2 - q1).cross(p2 - q1)
	return d1 * d2 < 0.0 and d3 * d4 < 0.0


static func _curves_cross(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for i in a.size() - 1:
		for j in b.size() - 1:
			if _segments_cross(a[i], a[i + 1], b[j], b[j + 1]):
				return true
	return false


func test_the_same_seed_gives_the_same_positions_and_another_seed_a_different_nudge() -> void:
	var m := _map(11)
	var a := MapLayout.compute(m, 99)
	var b := MapLayout.compute(m.duplicate(true), 99)
	assert_dict(a).is_equal(b)
	var c := MapLayout.compute(m, 100)
	assert_dict(a).is_not_equal(c)
	# Through the run: the same seed code, the same look.
	var r1 := CampaignRun.create("LAYOUT23")
	var r2 := CampaignRun.create("LAYOUT23")
	assert_dict(MapLayout.compute(r1.map, r1.derive("layout"))).is_equal(MapLayout.compute(r2.map, r2.derive("layout")))


func test_no_two_rooms_overlap_after_the_nudge() -> void:
	for sd in SEEDS:
		var m := _map(sd)
		var at := MapLayout.compute(m, sd * 7 + 3)
		var rects := []
		for r in m["rooms"]:
			rects.append([int(r["id"]), CampaignMapScreen.room_rect(String(r["kind"]), at[int(r["id"])])])
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				var hit: bool = (rects[i][1] as Rect2).intersects(rects[j][1])
				assert_bool(hit).override_failure_message("seed %d: rooms %d and %d overlap (%s, %s)" % [sd, rects[i][0], rects[j][0], rects[i][1], rects[j][1]]).is_false()


func test_no_two_threads_cross_after_the_nudge() -> void:
	for sd in SEEDS:
		var m := _map(sd)
		var at := MapLayout.compute(m, sd * 7 + 3)
		var groups := _edges(m)
		for t in groups:
			var edges: Array = groups[t]
			for i in edges.size():
				for j in range(i + 1, edges.size()):
					var e1: Array = edges[i]
					var e2: Array = edges[j]
					if e1[0] == e2[0] or e1[1] == e2[1]:
						continue   # threads from or to the same room meet there only
					var c1 := CampaignMapScreen.MapThreads.curve(at[e1[0]], at[e1[1]])
					var c2 := CampaignMapScreen.MapThreads.curve(at[e2[0]], at[e2[1]])
					assert_bool(_curves_cross(c1, c2)).override_failure_message("seed %d: threads %s and %s cross" % [sd, e1, e2]).is_false()


func test_floors_keep_their_order_spacing_and_band() -> void:
	for sd in SEEDS:
		var m := _map(sd)
		var at := MapLayout.compute(m, sd)
		for t in int(m["tiers"]):
			var ids := CampaignMap.floor_ids(m, t)
			for k in ids.size():
				var p: Vector2 = at[ids[k]]
				assert_float(absf(p.x - (MapLayout.COL0 + MapLayout.COL_STEP * t))).is_less_equal(MapLayout.JITTER.x + 0.5)
				assert_float(p.y).is_between(MapLayout.Y_MIN - MapLayout.JITTER.y - 0.5, MapLayout.Y_MAX + MapLayout.JITTER.y + 0.5)
				if k > 0:
					var gap: float = p.y - (at[ids[k - 1]] as Vector2).y
					assert_float(gap).override_failure_message("seed %d floor %d: gap %.1f" % [sd, t, gap]).is_greater_equal(MapLayout.GAP - 2.0 * MapLayout.JITTER.y - 1.0)
		assert_float((at[int(m["boss"])] as Vector2).x).is_equal(MapLayout.boss_x(int(m["tiers"])))


func test_the_layout_shortens_the_threads_against_even_rows() -> void:
	for sd in 20:
		var m := _map(sd)
		var laid := MapLayout.compute(m, 0, false)
		var even := {-1: Vector2(0, MapLayout.MID_Y), int(m["boss"]): Vector2(0, MapLayout.MID_Y)}
		for t in int(m["tiers"]):
			var ids := CampaignMap.floor_ids(m, t)
			for k in ids.size():
				even[ids[k]] = Vector2(0, MapLayout.MID_Y + (float(k) - float(ids.size() - 1) / 2.0) * MapLayout.SPREAD)
		var a := 0.0
		var b := 0.0
		for t in _edges(m):
			for e in _edges(m)[t]:
				a += pow((laid[e[0]] as Vector2).y - (laid[e[1]] as Vector2).y, 2.0)
				b += pow((even[e[0]] as Vector2).y - (even[e[1]] as Vector2).y, 2.0)
		assert_float(a).override_failure_message("seed %d: %.0f vs even %.0f" % [sd, a, b]).is_less_equal(b)


func test_spaced_keeps_order_gap_and_band() -> void:
	# Far apart already: unchanged.
	assert_array(MapLayout.spaced([300.0, 600.0], [1.0, 1.0], 185.0, 225.0, 830.0)).is_equal([300.0, 600.0])
	# Too close: pushed apart evenly about their mean.
	assert_array(MapLayout.spaced([500.0, 500.0], [1.0, 1.0], 100.0, 0.0, 1000.0)).is_equal([450.0, 550.0])
	# Out of order: pooled, kept in order.
	assert_array(MapLayout.spaced([600.0, 400.0], [1.0, 1.0], 100.0, 0.0, 1000.0)).is_equal([450.0, 550.0])
	# Past the band: held inside it.
	assert_array(MapLayout.spaced([100.0, 150.0], [1.0, 1.0], 185.0, 225.0, 830.0)).is_equal([225.0, 410.0])
	assert_array(MapLayout.spaced([900.0], [1.0], 185.0, 225.0, 830.0)).is_equal([830.0])
