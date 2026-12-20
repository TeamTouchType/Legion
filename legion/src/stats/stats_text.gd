class_name StatsText
extends RefCounted
## The player's statistics (PlayerStats) in words, for the Statistics dialog.

## A card needs this many of your duels before it can be "your best card".
const BEST_CARD_MIN_DUELS := 5


## The modal's list: [{"label", "value", "detail"}], in display order. Empty before any duel that
## counts (games against the bot never do). Pure over `data` (defaults to the stored record), so tests
## pass their own.
static func facts(data: Dictionary = {}) -> Array:
	if data.is_empty():
		data = PlayerStats.load_data()
	var duels: Array = PlayerStats.counted(data.get("duels", []))
	var out := []
	if duels.is_empty():
		return out
	var rated := duels.filter(func(x): return x["won"] != null)
	var wins := rated.filter(func(x): return x["won"] == true)
	var by_mode := {}
	for x in duels:
		by_mode[x["mode"]] = int(by_mode.get(x["mode"], 0)) + 1
	var parts := []
	for m in [["steam", "online"], ["lan", "LAN"], ["campaign", "campaign"]]:
		if by_mode.has(m[0]):
			parts.append("%d %s" % [by_mode[m[0]], m[1]])
	out.append(_fact("Duels played", str(duels.size()), ", ".join(parts)))
	if not rated.is_empty():
		out.append(_fact("Win rate", "%d%%" % roundi(100.0 * wins.size() / rated.size()),
			"%d won, %d lost" % [wins.size(), rated.size() - wins.size()]))
		for m in [["steam", "Online record"], ["lan", "LAN record"], ["campaign", "Campaign record"]]:
			var r := rated.filter(func(x): return x["mode"] == m[0])
			if not r.is_empty():
				var w := r.filter(func(x): return x["won"] == true).size()
				out.append(_fact(m[1], "%d - %d" % [w, r.size() - w], ""))
	var series: Array = PlayerStats.counted(data.get("series", [])).filter(func(x): return x["won"] != null)
	if not series.is_empty():
		var sw := series.filter(func(x): return x["won"] == true).size()
		out.append(_fact("Series won", "%d of %d" % [sw, series.size()], ""))
	if not rated.is_empty():
		var best := 0
		var run := 0
		for x in rated:
			run = run + 1 if x["won"] == true else 0
			best = maxi(best, run)
		out.append(_fact("Best win streak", str(best), ("current streak %d" % run) if run > 0 else ""))
	if not wins.is_empty():
		var fastest: int = wins.map(func(x): return int(x["turns"])).min()
		out.append(_fact("Fastest win", "%d turns" % fastest, ""))
	var longest: int = duels.map(func(x): return int(x["turns"])).max()
	out.append(_fact("Longest duel", "%d turns" % longest, ""))
	out.append_array(time_facts(duels))
	var hit: int = duels.map(func(x): return int(x.get("best_hit", 0))).max()
	if hit > 0:
		var dealt := 0
		for x in duels:
			dealt += int(x.get("damage", 0))
		out.append(_fact("Biggest single hit", "%d damage" % hit, "%d damage dealt in total" % dealt))
	var plays := {}
	for x in duels:
		for k in x.get("plays", {}):
			plays[k] = int(plays.get(k, 0)) + int(x["plays"][k])
	var top := _top(plays)
	if top != "":
		out.append(_fact("Most played card", card_name(top), "played %d times" % plays[top]))
	var best_card := _best_card(rated)
	if not best_card.is_empty():
		out.append(_fact("Your best card", card_name(best_card["id"]),
			"won %d of %d duels it was in your deck" % [best_card["w"], best_card["n"]]))
	var decks := {}
	for x in duels:
		if String(x.get("deck", "")) != "":
			decks[x["deck"]] = int(decks.get(x["deck"], 0)) + 1
	var fav := _top(decks)
	if fav != "":
		out.append(_fact("Favourite deck", fav, "%d duels" % decks[fav]))
	var picks := PlayerStats.draft_picks(data)
	var drafted := _top(picks)
	if drafted != "":
		out.append(_fact("Most drafted card", card_name(drafted), "picked %d times in %d drafts" % [picks[drafted], PlayerStats.drafts_completed(data)]))
	var summons := 0
	var spells := 0
	for x in duels:
		summons += int(x.get("summons", 0))
		spells += int(x.get("spells", 0))
	out.append(_fact("Units summoned", str(summons), "%d spells and traps used" % spells))
	return out


## Game-time facts (C2): total, average and longest duel by clock, and your average turn.
## Duels recorded before the clock existed (ms 0) are left out of the averages.
static func time_facts(duels: Array) -> Array:
	var out := []
	var ms := 0
	var timed := 0
	var longest := 0
	var tms := 0
	var tn := 0
	for x in duels:
		var m := int(x.get("ms", 0))
		ms += m
		if m > 0:
			timed += 1
			longest = maxi(longest, m)
		if int(x.get("tn", 0)) > 0:
			tms += int(x.get("tms", 0))
			tn += int(x.get("tn", 0))
	out.append(_fact("Time in duels", _duration(ms), ("%d timed duels" % timed) if timed > 0 and timed < duels.size() else ""))
	if timed > 0:
		out.append(_fact("Average duel", clock(int(ms / float(timed))), "longest %s" % clock(longest)))
	if tn > 0:
		out.append(_fact("Average turn", clock(int(tms / float(tn))), "over %d of your turns" % tn))
	return out


static func _fact(label: String, value: String, detail: String) -> Dictionary:
	return {"label": label, "value": value, "detail": detail}


## Key with the highest count (ties: the smaller key, so the result is stable).
static func _top(m: Dictionary) -> String:
	var best := ""
	for k in m:
		if int(m[k]) <= 0:
			continue
		if best == "" or int(m[k]) > int(m[best]) or (int(m[k]) == int(m[best]) and String(k) < best):
			best = String(k)
	return best


## Highest win rate among cards in at least BEST_CARD_MIN_DUELS of your decided duels.
static func _best_card(rated: Array) -> Dictionary:
	var n := {}
	var w := {}
	for x in rated:
		for k in x.get("cards", {}):
			n[k] = int(n.get(k, 0)) + 1
			if x["won"] == true:
				w[k] = int(w.get(k, 0)) + 1
	var best := {}
	for k in n:
		if n[k] < BEST_CARD_MIN_DUELS:
			continue
		var r: float = float(w.get(k, 0)) / int(n[k])
		if best.is_empty() or r > best["r"] or (is_equal_approx(r, best["r"]) and n[k] > best["n"]):
			best = {"id": String(k), "r": r, "w": int(w.get(k, 0)), "n": n[k]}
	return best


## Card name; names shared by several cards (Basic Mage of each Type) carry their Type.
static func card_name(id: String) -> String:
	var i := CardDB.current_id(int(id))   # a deleted card (2026-12-10 b) is named as its replacement
	if not CardDB.has(i):
		return "Card %s" % id
	var d: Dictionary = CardDB.get_def(i)
	var shared_name := CardDB.all().filter(func(c): return c["name"] == d["name"]).size() > 1
	return "%s (%s)" % [d["name"], d["type"]] if shared_name and String(d.get("type", "")) != "" else String(d["name"])


static func _duration(ms: int) -> String:
	var m := int(ms / 60000.0)
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [int(m / 60.0), m % 60]


## "m:ss" (or "h:mm:ss" from an hour), the duel clock format.
static func clock(ms: int) -> String:
	var s := int(maxi(ms, 0) / 1000.0)
	if s >= 3600:
		return "%d:%02d:%02d" % [int(s / 3600.0), int(s / 60.0) % 60, s % 60]
	return "%d:%02d" % [int(s / 60.0), s % 60]
