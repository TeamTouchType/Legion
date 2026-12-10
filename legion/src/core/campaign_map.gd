class_name CampaignMap
extends RefCounted
## The campaign's map (owner, 8 Dec 2026; design/campaign-mode.md): `tiers` floors of rooms and a boss,
## generated from the run's seed, so the same seed always gives the same map.
##
## Rules (data/mode_config.json "campaign" > "map"):
##   * every floor has min_rooms..max_rooms rooms (the last floor before the boss at most last_tier_max, so the
##     boss is not linked to more than max_links rooms), so the run always starts with at least two choices;
##   * links only join one floor to the next and never cross (a room's links go to neighbouring rooms of the
##     next floor, in order), every room has at least one link onward and at least one link in (no dead
##     ends: every room leads to the boss), and no room has more than max_links links onward or in;
##   * the first floor is all combats; elites and rests appear from their floors on; two elites or two rests
##     never follow each other on a link; the rest are mostly combats, with a few ? rooms.
## A room: {"id", "tier", "lane" (0..max_rooms - 1, its row), "kind" ("combat" | "elite" | "rest" |
## "unknown" | "boss"), "links" (ids of the rooms it leads to), "deck_id" (the encounter: the id of a campaign deck,
## CampaignDecks; "" for rooms without a fight), "deck" (the encounter of maps drawn without campaign decks and of runs
## saved before them: index of a Structure deck; -1 otherwise), "art" (the card shown on the map: the deck's main card), "rot" (tilt in degrees), "dx" / "dy"
## (no longer read: the screen's MapLayout places the rooms and nudges them from its own seed; still drawn here so
## a seed keeps the same map)}.

## The kinds of room.
const KINDS := ["combat", "elite", "rest", "unknown", "boss"]


## A new map for `seed_value` with settings `cfg` (the "map" block). The encounters are drawn from `enemy_decks` (the
## campaign decks, CampaignDecks.load_all(): each fight gets a deck of its floor and kind) or, when that is empty,
## from `decks` (the Structure decks, Series.load_starters()). Returns {"rooms": [...], "boss": id, "tiers": n}.
static func generate(seed_value: int, cfg: Dictionary, decks: Array, enemy_decks: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tiers := int(cfg.get("tiers", 12))
	var lo := int(cfg.get("min_rooms", 2))
	var hi := int(cfg.get("max_rooms", 4))
	var last_hi := int(cfg.get("last_tier_max", 3))
	var max_links := int(cfg.get("max_links", 3))
	var rooms := []
	var floors := []
	for t in tiers:
		var cap := last_hi if t == tiers - 1 else hi
		var n := rng.randi_range(lo, maxi(lo, cap))
		var lanes := _lanes(n, hi, rng)
		var ids := []
		for lane in lanes:
			var room := {"id": rooms.size(), "tier": t, "lane": lane, "kind": "combat", "links": [], "deck": -1, "deck_id": "", "art": -1,
				"rot": rng.randf_range(-5.0, 5.0), "dx": rng.randf_range(-10.0, 10.0), "dy": rng.randf_range(-12.0, 12.0)}
			rooms.append(room)
			ids.append(room["id"])
		floors.append(ids)
	var boss := {"id": rooms.size(), "tier": tiers, "lane": 0, "kind": "boss", "links": [], "deck": -1, "deck_id": "", "art": -1,
		"rot": 0.0, "dx": 0.0, "dy": 0.0}
	rooms.append(boss)
	for t in tiers - 1:
		# A walk that would give a room too many links is rolled again (rare: a short floor feeding a long one).
		for attempt in 40:
			for id in floors[t]:
				rooms[id]["links"] = []
			_link_floors(rooms, floors[t], floors[t + 1], max_links, float(cfg.get("extra_link_chance", 0.35)), rng)
			if _within(rooms, floors[t], floors[t + 1], max_links):
				break
	for id in floors[tiers - 1]:
		rooms[id]["links"] = [boss["id"]]
	_assign_kinds(rooms, floors, cfg, rng)
	_balance_kinds(rooms, cfg, rng)
	if enemy_decks.is_empty():
		_assign_encounters(rooms, decks, rng)
	else:
		assign_campaign_decks(rooms, enemy_decks, rng)
	return {"rooms": rooms, "boss": boss["id"], "tiers": tiers}


## `n` distinct rows of `hi`, in order, spread so a floor of fewer rooms sits around the middle.
static func _lanes(n: int, hi: int, rng: RandomNumberGenerator) -> Array:
	var all := range(hi)
	while all.size() > n:
		all.remove_at(rng.randi_range(0, all.size() - 1))
	return all


## Links floor `a` to floor `b` (room ids, in row order): a monotone walk covers every room of both (so the
## links never cross and none is left without one), then a few extra non-crossing links add branches.
static func _link_floors(rooms: Array, a: Array, b: Array, max_links: int, extra: float, rng: RandomNumberGenerator) -> void:
	var i := 0
	var j := 0
	var inc := {}
	_link(rooms, a[i], b[j], inc)
	while i < a.size() - 1 or j < b.size() - 1:
		var can_i := i < a.size() - 1
		var can_j := j < b.size() - 1
		# A room already at its limit must not take another link: move past it.
		var full_a: bool = rooms[a[i]]["links"].size() >= max_links
		var full_b: bool = int(inc.get(b[j], 0)) >= max_links
		var step := rng.randi_range(0, 2)        # 0: next of a, 1: next of b, 2: both
		if full_a and can_i:
			step = 2 if (full_b and can_j) else 0
		elif full_b and can_j:
			step = 1
		if step == 0 and not can_i:
			step = 1
		if step == 1 and not can_j:
			step = 0
		if step == 2 and not (can_i and can_j):
			step = 0 if can_i else 1
		match step:
			0: i += 1
			1: j += 1
			2:
				i += 1
				j += 1
		_link(rooms, a[i], b[j], inc)
	# Extra branches: a room may also lead to the next room down of the next floor when that crosses nothing.
	for k in a.size():
		if rng.randf() >= extra:
			continue
		var from: int = a[k]
		var links: Array = rooms[from]["links"]
		if links.size() >= max_links:
			continue
		var last: int = links.max()
		var pos := b.find(last)
		if pos == -1 or pos + 1 >= b.size():
			continue
		var to: int = b[pos + 1]
		if int(inc.get(to, 0)) >= max_links:
			continue
		# No crossing: no room further down this floor may link above `to`.
		var crosses := false
		for k2 in range(k + 1, a.size()):
			for t2 in rooms[a[k2]]["links"]:
				if b.find(t2) < pos + 1:
					crosses = true
		if not crosses:
			_link(rooms, from, to, inc)


## True when no room of floors `a` / `b` has more than `max_links` links onward / in.
static func _within(rooms: Array, a: Array, b: Array, max_links: int) -> bool:
	var inc := {}
	for id in a:
		if rooms[id]["links"].size() > max_links:
			return false
		for to in rooms[id]["links"]:
			inc[to] = int(inc.get(to, 0)) + 1
	for id in b:
		if int(inc.get(id, 0)) > max_links:
			return false
	return true


static func _link(rooms: Array, from: int, to: int, inc: Dictionary) -> void:
	if not (to in rooms[from]["links"]):
		rooms[from]["links"].append(to)
		inc[to] = int(inc.get(to, 0)) + 1


## The room kinds (see the class notes).
static func _assign_kinds(rooms: Array, floors: Array, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	var weights: Dictionary = cfg.get("weights", {"combat": 0.62, "unknown": 0.16, "elite": 0.11, "rest": 0.11})
	var elite_from := int(cfg.get("elite_from_tier", 3))
	var rest_from := int(cfg.get("rest_from_tier", 3))
	var parents := {}
	for r in rooms:
		for to in r["links"]:
			if not parents.has(to):
				parents[to] = []
			parents[to].append(r["id"])
	for t in floors.size():
		for id in floors[t]:
			var room: Dictionary = rooms[id]
			if t == 0:
				room["kind"] = String(cfg.get("first_tier", "combat"))
				continue
			var w := {}
			for k in weights:
				w[k] = float(weights[k])
			if t < elite_from:
				w.erase("elite")
			if t < rest_from:
				w.erase("rest")
			# Two elites or two rests never follow each other.
			for par in parents.get(id, []):
				var pk := String(rooms[par]["kind"])
				if pk in ["elite", "rest"]:
					w.erase(pk)
			room["kind"] = _pick(w, rng)


## Brings each kind of room within its [min, max] of cfg "counts" (owner, 9 Dec 2026, batch 4: 3-5 rests, and a
## few more ? rooms and elites): rooms over a maximum become combats, then combats become the kinds short of their
## minimum where the rules allow (not the first floor; elites and rests from their floors on; never an elite after an
## elite or a rest after a rest, either way along a link). Drawn from `rng`, so a seed keeps its map.
static func _balance_kinds(rooms: Array, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	var counts: Dictionary = cfg.get("counts", {})
	if counts.is_empty():
		return
	var from := {"elite": int(cfg.get("elite_from_tier", 3)), "rest": int(cfg.get("rest_from_tier", 3)), "unknown": 1}
	var parents := {}
	for r in rooms:
		for to in r["links"]:
			if not parents.has(to):
				parents[to] = []
			parents[to].append(r["id"])
	var of_kind := func(k: String) -> Array:
		return rooms.filter(func(r): return String(r["kind"]) == k).map(func(r): return int(r["id"]))
	for k in ["rest", "elite", "unknown"]:
		if not counts.has(k):
			continue
		var hi := int(counts[k][1])
		var have: Array = of_kind.call(k)
		while have.size() > hi:
			var id: int = have[rng.randi_range(0, have.size() - 1)]
			rooms[id]["kind"] = "combat"
			have.erase(id)
	for k in ["rest", "elite", "unknown"]:
		if not counts.has(k):
			continue
		var lo := int(counts[k][0])
		var have: Array = of_kind.call(k)
		var pool: Array = (of_kind.call("combat") as Array).filter(func(id): return int(rooms[id]["tier"]) >= int(from[k]))
		while have.size() < lo and not pool.is_empty():
			var id: int = pool[rng.randi_range(0, pool.size() - 1)]
			pool.erase(id)
			if k in ["elite", "rest"]:
				var near: Array = (rooms[id]["links"] as Array) + (parents.get(id, []) as Array)
				if near.any(func(n): return String(rooms[n]["kind"]) == k):
					continue
			rooms[id]["kind"] = k
			have.append(id)


static func _pick(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return String(k)
	return "combat"


## Each fight's campaign deck (owner, 9 Dec 2026, batch 4): a deck of the room's floor (its "tier" + 1; the boss: a
## boss deck) and kind, drawn from `rng`, not one already on that floor while another fits (CampaignDecks.pick); the
## room's map card is the deck's main card (else one of its units).
static func assign_campaign_decks(rooms: Array, enemy_decks: Array, rng: RandomNumberGenerator) -> void:
	var used := {}
	for room in rooms:
		var kind := String(room["kind"])
		if not (kind in ["combat", "elite", "boss"]):
			continue
		var floor_no := int(room["tier"]) + 1
		if not used.has(floor_no):
			used[floor_no] = []
		var dk := CampaignDecks.pick(enemy_decks, floor_no, kind, rng, used[floor_no])
		if dk.is_empty():
			continue
		used[floor_no].append(String(dk["id"]))
		room["deck_id"] = String(dk["id"])
		room["deck"] = -1
		var art := int(dk["main_card"])
		if art <= 0 or CardDB.get_def(art).is_empty():
			var units := _units(dk)
			art = units[0] if not units.is_empty() else -1
		room["art"] = art


## Each fight's encounter deck and every room's map card: a unit of its deck (the boss: its strongest). Maps drawn
## without campaign decks (the file missing).
static func _assign_encounters(rooms: Array, decks: Array, rng: RandomNumberGenerator) -> void:
	for room in rooms:
		if not (room["kind"] in ["combat", "elite", "boss"]) or decks.is_empty():
			continue
		var di := rng.randi_range(0, decks.size() - 1)
		room["deck"] = di
		var units := _units(decks[di])
		if units.is_empty():
			continue
		if room["kind"] == "boss":
			units.sort_custom(func(x, y): return _power(x) > _power(y))
			room["art"] = units[0]
		else:
			room["art"] = units[rng.randi_range(0, units.size() - 1)]


## The non-basic units of Structure deck `dk` (Main and Extra), distinct ids.
static func _units(dk: Dictionary) -> Array:
	var out := []
	for id in dk.get("main", []) + dk.get("extra", []):
		var d := CardDB.get_def(int(id))
		if d.is_empty() or String(d["category"]) in ["basic_unit", "spell", "trap", "power"]:
			continue
		if not (int(id) in out):
			out.append(int(id))
	return out


static func _power(id: int) -> int:
	var d := CardDB.get_def(id)
	var a = d.get("atk", 0)
	var b = d.get("def", 0)
	return (int(a) if (a is int or a is float) else 0) + (int(b) if (b is int or b is float) else 0)


# ---------------------------------------------------------------- queries

## The ids of the rooms of floor `t`, in row order.
static func floor_ids(m: Dictionary, t: int) -> Array:
	var out := []
	for r in m["rooms"]:
		if int(r["tier"]) == t:
			out.append(int(r["id"]))
	out.sort_custom(func(a, b): return int(m["rooms"][a]["lane"]) < int(m["rooms"][b]["lane"]))
	return out


## The rooms that lead into room `id`.
static func parents(m: Dictionary, id: int) -> Array:
	var out := []
	for r in m["rooms"]:
		if id in r["links"]:
			out.append(int(r["id"]))
	return out


## True when every room can reach the boss and every room past the first floor can be reached (no dead ends).
static func connected(m: Dictionary) -> bool:
	var boss := int(m["boss"])
	for r in m["rooms"]:
		var id := int(r["id"])
		if id != boss and (r["links"] as Array).is_empty():
			return false
		if int(r["tier"]) > 0 and parents(m, id).is_empty():
			return false
	return true


## The rooms reachable going on from room `from` along the links (`from` itself not included); -1 (the start, before
## the first floor): every room. Owner, 10 Dec 2026 (b, #27): a room the player can no longer reach is greyed.
static func ahead(m: Dictionary, from: int) -> Dictionary:
	var out := {}
	if from == -1:
		for r in m["rooms"]:
			out[int(r["id"])] = true
		return out
	var todo: Array = (m["rooms"][from]["links"] as Array).duplicate()
	while not todo.is_empty():
		var id := int(todo.pop_back())
		if out.has(id):
			continue
		out[id] = true
		todo.append_array(m["rooms"][id]["links"])
	return out


## The rooms that lead to room `to` along the links (`to` itself not included).
static func behind(m: Dictionary, to: int) -> Dictionary:
	var into := {}
	for r in m["rooms"]:
		for l in r["links"]:
			if not into.has(int(l)):
				into[int(l)] = []
			into[int(l)].append(int(r["id"]))
	var out := {}
	var todo: Array = (into.get(to, []) as Array).duplicate()
	while not todo.is_empty():
		var id := int(todo.pop_back())
		if out.has(id):
			continue
		out[id] = true
		todo.append_array(into.get(id, []))
	return out


## The rooms on some route from room `from` (-1: the start) to the boss that passes through room `via` (owner, 10 Dec
## 2026, b #22: hovering a room keeps only those routes lit): `from`, the rooms between it and `via`, `via` and every
## room after `via` (each leads on to the boss: no dead ends). Empty when `via` cannot be reached from `from`.
static func through(m: Dictionary, from: int, via: int) -> Dictionary:
	var out := {}
	if via != from and not ahead(m, from).has(via):
		return out
	out[from] = true
	out[via] = true
	var mid := behind(m, via)
	var reach := ahead(m, from)
	for id in mid:
		if reach.has(id):
			out[id] = true
	for id in ahead(m, via):
		out[id] = true
	return out
