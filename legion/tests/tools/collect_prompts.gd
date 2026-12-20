extends SceneTree
## Plays seeded random games over every implemented card and keeps one real view per distinct prompt shape the engine
## sends (its kind, how many picks, which answers it offers, what it shows), for
## tests/integration/ui/prompt_pane_golden_test.gd. The views are stored, so that test does not depend on the rules.
##
##   godot --headless --path legion -s res://tests/tools/collect_prompts.gd -- --out=<file> [--games=N]
##
## Then record the pane's answers to them: see the test's header.

const TURNS := 60
const STEPS := 1500

var opts := {"games": 200, "out": ""}
var shapes := {}
var counts := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	SeriesStore.DIR = "user://test_saves_prompts"
	PlayerProgress.persist = false
	CardDB.ensure_loaded()
	for i in int(opts["games"]):
		_game(i)
	var keys := shapes.keys()
	keys.sort()
	var out := []
	for k in keys:
		out.append(shapes[k])
		print("%5d  %s" % [counts[k], k])
	var raw := var_to_bytes(out)
	var f := FileAccess.open(String(opts["out"]), FileAccess.WRITE)
	f.store_64(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	print("COLLECTED %d shapes, %d bytes" % [out.size(), FileAccess.get_file_as_bytes(String(opts["out"])).size()])
	quit(0)


func _deck(rng: RandomNumberGenerator) -> Array:
	var by := {}
	for d in CardDB.all():
		if CardScripts.is_implemented(d["id"]) and not CardDB.is_disabled(int(d["id"])):
			var c := String(d["category"])
			if not by.has(c):
				by[c] = []
			by[c].append(int(d["id"]))
	var deck := []
	for c in by:
		var n := 6 if c == "unit" else 4 if c in ["basic_unit", "spell", "trap"] else 3
		for k in n:
			deck.append(by[c][rng.randi_range(0, by[c].size() - 1)])
	return deck


func _who(m: MatchEngine) -> int:
	return int(m.pending["player"]) if not m.pending.is_empty() else m.active


func _command(v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pd: Dictionary = v.get("pending", {})
	if not pd.is_empty():
		var list: Array = pd.get("options", [])
		for attempt in 12:
			var n := rng.randi_range(int(pd.get("min", 1)), mini(int(pd.get("max", 1)), list.size()))
			var idx := list.map(func(o): return int(o["i"]))
			var pick := []
			for k in n:
				pick.append(idx.pop_at(rng.randi_range(0, idx.size() - 1)))
			if MatchView.multi_pick_error(pd, pick) == "":
				return {"t": "choose", "id": pd["id"], "indices": pick}
		return {"t": "cancel", "id": pd["id"]}
	var plays: Array = v.get("actions", []).filter(func(a): return bool(a.get("ok", false)) and String(a["t"]) != "next_phase")
	if not plays.is_empty() and rng.randf() < 0.85:
		var a: Dictionary = plays[rng.randi_range(0, plays.size() - 1)]
		var cmd := {}
		for k in ["t", "uid", "idx", "stance", "mode", "target", "id"]:
			if a.has(k):
				cmd[k] = a[k]
		return cmd
	return {"t": "next_phase"}


func _game(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41007 + i * 97
	var m := MatchEngine.new()
	m.setup([_deck(rng), _deck(rng)], i % 2, 5001 + i, {"names": ["Rowan", "Juniper"], "start_hp": 60, "hidden_response_windows": i % 3 == 0, "fatigue_damage": 2})
	var steps := 0
	while m.winner == -1 and m.turn <= TURNS and steps < STEPS:
		steps += 1
		var who := _who(m)
		if m.pending.is_empty():
			m.players[who]["ap"] = maxi(int(m.players[who]["ap"]), 4)
		var v := MatchView.build(m, who)
		if not m.pending.is_empty():
			_keep(m, v, who)
		if m.submit(who, _command(v, rng)) != "":
			if m.pending.is_empty():
				m.submit(m.active, {"t": "next_phase"})
				continue
			var pd := m.pending
			var k := clampi(int(pd["min"]), 0, (pd["options"] as Array).size())
			if m.submit(_who(m), {"t": "choose", "id": pd["id"], "indices": range(k)}) != "" \
					and m.submit(_who(m), {"t": "cancel", "id": pd["id"]}) != "":
				return


func _keep(m: MatchEngine, v: Dictionary, who: int) -> void:
	var key := shape(v["pending"], who)
	counts[key] = int(counts.get(key, 0)) + 1
	if shapes.has(key):
		return
	var view := v.duplicate(true)
	view["log"] = []
	shapes[key] = {"shape": key, "you": who, "match": view}
	# The same moment as the other seat sees it (the wait notice), once per kind.
	var wait := "wait %s" % v["pending"]["kind"]
	counts[wait] = int(counts.get(wait, 0)) + 1
	if not shapes.has(wait):
		var other := MatchView.build(m, 1 - who).duplicate(true)
		other["log"] = []
		shapes[wait] = {"shape": wait, "you": 1 - who, "match": other}


## What a prompt looks like to the pane, without the cards it happens to name: its kind and flags, the kinds of answers,
## whether the list is long, and what a response reacts to.
static func shape(pd: Dictionary, me: int) -> String:
	var kind := String(pd["kind"])
	var options: Array = pd["options"]
	var parts: PackedStringArray = [kind]
	if int(pd["max"]) > 1:
		parts.append("several")
	if pd.get("total_exact", false):
		parts.append("pays")
	for flag in ["cancellable", "reaction"]:
		if pd.get(flag, false):
			parts.append(flag)
	var kinds := {}
	var zones := {}
	var longest := 0
	for o in options:
		var label := String(o["label"])
		if o.has("slot"):
			kinds["zone"] = true
		elif o.has("ref"):
			kinds["mine" if int(o["ref"]["p"]) == me else "theirs"] = true
		elif o.has("card"):
			var zone := String(o["card"].get("zone", ""))
			kinds["hand" if zone == "hand" else "pile"] = true
			zones[zone] = true
		elif label in ["Pass", "No", "Skip"] or label.begins_with("Skip "):
			kinds["decline"] = true
		else:
			longest = maxi(longest, label.length())
			kinds["status" if _names_status(label) else "type" if UIStyle.TYPE_COLORS.has(label) else "text"] = true
	var names := kinds.keys()
	names.sort()
	parts.append("+".join(names))
	if zones.size() > 1:
		parts.append("%d sources" % zones.size())
	if longest > 18:
		parts.append("long labels")
	if kind in ["trap_response", "order"]:
		parts.append("%d options" % options.size())
	elif options.size() > 5 and (kinds.has("pile") or kind == "mode"):
		parts.append("many" if options.size() > 12 else "more than five")
	if kind != "select":
		for e in pd.get("mentions", []):
			parts.append("@%s%s" % [e["role"], "?" if (e.get("card", {}) as Dictionary).get("hidden", false) else ""])
	elif not (pd.get("mentions", []) as Array).is_empty():
		parts.append("@event")
	return " ".join(parts)


static func _names_status(label: String) -> bool:
	return CardDB.STATUS_ORDER.any(func(k): return label.trim_prefix("1 ").trim_prefix("2 ").trim_prefix("3 ") == CardDB.status_name(k))
