extends GdUnitTestSuite
## Card collection online (owner, 10 Dec 2026, design/card-collection.md: "your copies' finish/art and your chosen
## borders show on your cards in every view, including your opponent's screen online"): over a real ENet connection
## each seat's "custom_deck" carries its looks; the host validates them and both seats' views show each seat's cards
## with their owner's looks. A forged look falls back to default.

const PORT := 24881
const BASIC := 1
const UNIT := 7
const FUSION := 59

var host: NetSession
var client: NetSession
var roots: Array = []
var errs: Array = [[], []]


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	var hroot := Node.new()
	hroot.name = "LH"
	add_child(hroot)
	var croot := Node.new()
	croot.name = "LC"
	add_child(croot)
	roots = [hroot, croot]
	host = NetSession.new()
	hroot.add_child(host)
	client = NetSession.new()
	croot.add_child(client)
	errs = [[], []]
	host.local_seat.status_changed.connect(func(t): errs[0].append(t))
	client.local_seat.status_changed.connect(func(t): errs[1].append(t))


func after_test() -> void:
	for n in roots:
		n.queue_free()
	roots = []
	for i in 5:
		await get_tree().process_frame


func _wait(cond: Callable, frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 1000 / 60
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _deck() -> Array:
	var d := [UNIT, UNIT, FUSION]
	for i in 17:
		d.append(BASIC)
	return d


func _uids(m: MatchEngine, p: int, id: int) -> Array:
	var out := []
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == p and int(m.cards[uid]["id"]) == id:
			out.append(uid)
	return out


## The card view of `uid` in seat `seat`'s latest view (Field units of either seat, or the seat's own Hand / Extra).
func _seen(seat: int, uid: int) -> Dictionary:
	var v: Dictionary = (host.local_seat if seat == 0 else client.local_seat).last_view
	var mv: Dictionary = v.get("match", {})
	for pv in mv.get("players", []):
		for z in ["units", "hand", "extra"]:
			for c in pv.get(z, []):
				if c is Dictionary and int(c.get("uid", -1)) == uid:
					return c
	return {}


func test_each_seats_looks_show_in_both_views(timeout := 60000) -> void:
	assert_str(host.host_enet(PORT, {"seed": 77, "best_of": 3, "deck_mode": "starter"})).is_empty()
	assert_str(client.join_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not client.local_seat.last_view.is_empty())).is_true()
	host.local_seat.send({"t": "custom_deck", "cards": _deck(), "name": "Host deck",
		"looks": {str(UNIT): {"v": ["holo", "holo"], "b": "gold"}}})
	client.local_seat.send({"t": "custom_deck", "cards": _deck(), "name": "Client deck",
		"looks": {str(FUSION): {"v": ["alt_ultra"], "b": "elemental"}, str(UNIT): {"v": ["forged!"], "b": "<x>"}}})
	var ok: bool = await _wait(func(): return host.series.stage == Series.STAGE_GAME)
	assert_bool(ok).override_failure_message("errors: %s / %s, stage %s" % [errs[0], errs[1], host.series.stage]).is_true()
	var m: MatchEngine = host.series.game
	# The host validated the client's map: the forged UNIT entry is dropped.
	assert_dict(host.series.seat_looks(1)).is_equal({str(FUSION): {"v": ["alt_ultra"], "b": "elemental"}})
	# One host UNIT and the client's FUSION summoned onto the Field: visible to both seats.
	var hu: int = _uids(m, 0, UNIT)[0]
	var cf: int = _uids(m, 1, FUSION)[0]
	m.place_unit(hu, 0, 0, "atk")
	m.place_unit(cf, 1, 0, "atk")
	host._broadcast()
	assert_bool(await _wait(func(): return not _seen(1, hu).is_empty() and not _seen(1, cf).is_empty())).is_true()
	for seat in [0, 1]:
		var a := _seen(seat, hu)
		assert_str(String(a.get("finish", ""))).is_equal("holo")
		assert_str(String(a.get("border", ""))).is_equal("gold")
		var b := _seen(seat, cf)
		assert_bool(bool(b.get("alt_art", false))).is_true()
		assert_str(String(b.get("alt_rarity", ""))).is_equal("ultra")
		assert_str(String(b.get("finish", ""))).is_equal("holo")
		assert_str(String(b.get("border", ""))).is_equal("elemental")
	# The client's UNIT copies (forged look) are default everywhere.
	for uid in _uids(m, 1, UNIT):
		assert_bool(m.cards[uid].has("look")).is_false()
