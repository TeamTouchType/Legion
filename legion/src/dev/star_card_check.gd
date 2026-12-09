extends SceneTree
## Dev-only (owner, 9 Dec 2026, batch 4): how the campaign bot's star-card rule (BotBrain.star_card) changes how often
## and how soon a deck brings out its main card. Headless:
##   godot --headless --path legion -s res://src/dev/star_card_check.gd -- --deck=t09-c1 --vs=t09-c2 --games=20
## Bot v1 search (DEEP off, as the deck arena), both seats alike; seat 1 plays --deck with the rule on or off.

const TURN_LIMIT := 120
const STEP_LIMIT := 5000

var opts := {"deck": "t09-c1", "vs": "t09-c2", "games": 20}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() == 2 else true
	_run.call_deferred()


func _deck(id: String) -> Dictionary:
	for d in JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_decks.json"))["decks"]:
		if String(d["id"]) == id:
			return d
	return {}


func _run() -> void:
	CardDB.ensure_loaded()
	BotBrain.tune({"DEEP": 1 if opts.has("deep") else 0})
	if opts.has("w_star"):
		BotBrain.tune({"W_STAR": float(opts["w_star"]), "W_STAR_HAND": float(opts.get("w_hand", BotBrain.W_STAR_HAND))})
	var me := _deck(String(opts["deck"]))
	var foe := _deck(String(opts["vs"]))
	var star := int(me["main_card"])
	print("deck %s (%s), star %d %s, vs %s" % [me["id"], me["name"], star, CardDB.get_def(star)["name"], foe["id"]])
	for on in [false, true]:
		var seen := 0
		var turns := 0
		var wins := 0
		var drawn := 0
		var playable := 0
		var n := int(opts["games"])
		for g in n:
			var r := _play((foe["main"] + foe["extra"]), (me["main"] + me["extra"]), g % 2, 1000 + g, star if on else -1, star)
			if int(r["first"]) != -1:
				seen += 1
				turns += int(r["first"])
			if int(r["winner"]) == 1:
				wins += 1
			drawn += 1 if bool(r["drawn"]) else 0
			playable += 1 if bool(r["playable"]) else 0
		print("rule %s: in Hand in %d, playable (Hand, Setup/Recovery, AP, free zone) in %d, on the field in %d of %d games, avg first turn %.1f, deck won %d/%d" % [
			"ON " if on else "OFF", drawn, playable, seen, n, float(turns) / maxf(1.0, float(seen)), wins, n])
	quit()


## One game: seat 1 plays `d1` (its star `star_on`, -1 = rule off); returns the turn `star` first stood on seat 1's
## Field (-1: never) and the winner.
func _play(d0: Array, d1: Array, first: int, seed_value: int, star_on: int, star: int) -> Dictionary:
	var m := MatchEngine.new()
	m.setup([d0.map(func(i): return int(i)), d1.map(func(i): return int(i))], first, seed_value,
		{"names": ["Player", "Enemy"], "start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
	var brains := [BotBrain.new(0, seed_value * 2 + 1), BotBrain.new(1, seed_value * 2 + 2)]
	brains[1].star_card = star_on
	var steps := 0
	var per_turn := 0
	var last_turn := -1
	var first_seen := -1
	var drawn := false
	var playable := false
	while m.winner == -1 and m.turn <= TURN_LIMIT and steps < STEP_LIMIT:
		steps += 1
		if first_seen == -1:
			for u in m.field_units(1):
				if int(m.cards[u]["id"]) == star:
					first_seen = m.turn
		for u in m.players[1]["hand"]:
			if int(m.cards[u]["id"]) == star:
				drawn = true
				if m.validate(1, {"t": "summon", "uid": u, "stance": "atk"}) == "":
					playable = true
		var who := m.active if m.pending.is_empty() else int(m.pending["player"])
		if m.turn != last_turn:
			last_turn = m.turn
			per_turn = 0
		per_turn += 1
		var cmd: Dictionary = brains[who].decide(m)
		if cmd.is_empty():
			break
		if per_turn > 80 and m.pending.is_empty():
			cmd = {"t": "next_phase"}
		if m.submit(who, cmd) != "":
			if not m.pending.is_empty() and int(m.pending["player"]) == who:
				if m.pending["cancellable"] and m.submit(who, {"t": "cancel", "id": m.pending["id"]}) == "":
					continue
				var k: int = clampi(int(m.pending["min"]), 1, maxi(1, m.pending["options"].size()))
				m.submit(who, {"t": "choose", "id": m.pending["id"], "indices": range(k)})
			elif m.pending.is_empty() and m.active == who:
				m.submit(who, {"t": "next_phase"})
	return {"first": first_seen, "winner": m.winner, "drawn": drawn, "playable": playable}
