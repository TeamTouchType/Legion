class_name RunHistory
extends RefCounted
## The player's game history (owner, 10 Dec 2026 b, #13; designs run-history-campaign.png / run-history-duel.png): one
## record per campaign run that ended (won, lost or abandoned) and per duel series that ended (won, lost, or left by
## the player) against a person (LAN, Steam) or against the bot in the mode that pays gems (the bot picked its own
## deck, SeriesGems.pays_view). Bot practice (the player chose the bot's deck), the tutorial and spectating
## are not recorded, as the statistics leave them out (StatsObserver.recorded_mode). The History screen
## (HistoryScreen) lists the records.
##
## Storage: a local file of its own (user://run_history.json; the TEST path in automated runs, like PlayerStats), the
## newest MAX_RUNS records kept, every field typed and bounded (`sanitize`). It is not part of PlayerStats, so the
## statistics' cloud copy and its schema are unchanged.
## Cloud copy (owner, 10 Dec 2026 b: "Game history should sync to the cloud yes"): HistorySync keeps the records in a
## document of their own, player_history/{Steam hash}, beside the statistics' (docs/telemetry/README.md "Cloud game
## history"). Copies are merged, never overwritten (`merge`: the union by record id, the newer of a record kept on both,
## the newest MAX_RUNS by date). Only `runs` is shared (`shared`); the open series stay on this computer. Like
## PlayerStats, the file belongs to one Steam account (`account`, `use_account`), so two accounts never mix.
##
## Recording: campaign runs through record_campaign (main.gd at a run's end and the abandon paths, CampaignRun's
## abandon_saved, the in-game Abandon campaign); series through a Tracker that the game screen feeds every view (it
## records the view that ends the series, or the last one when the player forfeits and leaves), and SeriesStore.delete
## for a saved series that is thrown away (record_abandoned_save). Between sessions of a saved series the time played
## and each game's rewards wait under "open" (by series id).
##
## A record (every key always present after sanitize):
##   id, kind ("campaign" | "series"), result ("victory" | "defeat" | "abandoned"), t (Unix end), secs (played),
##   title, gems (the gems the run or series paid), deck (card ids), upgrades (each copy's upgrade keys);
##   campaign: seed, floor, floors, hp, max_hp, elites, path (room kinds in order), arts (the card each of those rooms
##             showed on the map, -1 for a room without one: a ? or rest room; [] in a record from before 14 Dec 2026,
##             owner #30, whose rooms then show no card), boss, foe;
##   series: opp, mode, best_of, score [you, them], art (the opponent's card shown for them), deck_name,
##           games [{won, hp [you, them], turns, mvp (your most played card, -1), events (reward kinds), forfeit}].

const PLAYER_PATH := "user://run_history.json"
const TEST_PATH := "user://test_run_history.json"
const VERSION := 1
## The newest records kept (the file stays small).
const MAX_RUNS := 100
const MAX_DECK := 120
const MAX_PATH := 32
const MAX_GAMES := 15
const MAX_EVENTS := 12
const MAX_OPEN := 12
## The cloud copy leaves out opponents' names (another player's chosen name or Steam persona: the privacy note promises
## no Steam names are sent). A record that came only from the cloud names its opponent OPPONENT; this computer's own
## record, with the real name, wins over that copy (`_newer`). Owner question: set true to share the names.
const SHARE_OPPONENT_NAMES := false
const OPPONENT := "Opponent"
## Records looked at when cleaning a list (a hostile cloud copy may hold far more; the newest are taken).
const MAX_SCAN := 400
const KIND_CAMPAIGN := "campaign"
const KIND_SERIES := "series"
const KINDS := [KIND_CAMPAIGN, KIND_SERIES]
const RESULTS := ["victory", "defeat", "abandoned"]
## The list's filters (the History screen's tabs, in order).
const FILTERS := ["all", KIND_CAMPAIGN, KIND_SERIES]
## Series modes that are recorded: against a person. Against the bot only when it pays gems (records_series).
const PERSON_MODES := ["lan", "steam"]
## The reward kinds a game's events name, by the first words of Series' reward log lines ("Drafted Chaos Witch").
const EVENT_PREFIXES := [["Drafted", "draft"], ["Claimed", "claim"], ["Added another", "basic"], ["Added", "add"],
	["Duplicated", "duplicate"], ["Upgraded", "upgrade"], ["Removed", "remove"], ["Changed", "basic"], ["Healed", "heal"]]
const EVENT_KINDS := ["draft", "claim", "add", "duplicate", "upgrade", "remove", "basic", "heal"]
const ROOM_KINDS := ["combat", "elite", "rest", "unknown", "boss"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Automated runs (GdUnit, `-s` scripts, shot drivers) use TEST_PATH, so they never touch the player's own history.
static var PATH := _default_path()
## Bumped on every change (an open History screen can poll it).
static var revision: int = 0
static var _cache: Dictionary = {}


static func _default_path() -> String:
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "-s" or args[i] == "--script" or String(args[i]).contains("GdUnitCmdTool"):
			return TEST_PATH
	for a in OS.get_cmdline_user_args():
		if String(a).contains("shots"):
			return TEST_PATH
	return PLAYER_PATH


static func empty() -> Dictionary:
	return {"version": VERSION, "account": "", "runs": [], "open": {}}


# ------------------------------------------------------------------ the store

## The stored history (loaded once, then cached).
static func load_data() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	_cache = sanitize(d)
	return _cache


static func save() -> void:
	revision += 1
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(load_data()))


## Forgets the cached copy (tests, or after the file was replaced).
static func forget() -> void:
	_cache = {}
	revision += 1


## Deletes the history and any other account's set-aside copy (tests and dev drivers only; there is no player-facing
## reset).
static func clear() -> void:
	_cache = {}
	revision += 1
	for p in [PATH] + _stash_files():
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ------------------------------------------------------------------ accounts and the cloud copy

## Makes `hash` (a Steam-ID hash, "" for none) the owner of the active history, as PlayerStats.use_account: a history
## that was never linked (every file before the cloud copy) is adopted by the first account; another account's is set
## aside in its own file and this account's own (if this computer has one) becomes active.
static func use_account(hash: String) -> void:
	if hash == "":
		return
	var data := load_data()
	var cur := String(data["account"])
	if cur == hash:
		return
	if cur == "":
		data["account"] = hash
		save()
		return
	var f := FileAccess.open(stash_path(cur), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
	var sp := stash_path(hash)
	var other = JSON.parse_string(FileAccess.get_file_as_string(sp)) if FileAccess.file_exists(sp) else null
	_cache = sanitize(other)
	_cache["account"] = hash
	if FileAccess.file_exists(sp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	save()


## Where account `hash`'s history waits while another account is active.
static func stash_path(hash: String) -> String:
	return "%s_%s.json" % [PATH.get_basename(), hash.substr(0, 32)]


static func _stash_files() -> Array:
	var out := []
	var dir := PATH.get_base_dir()
	var stem := PATH.get_file().get_basename() + "_"
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		if f.begins_with(stem) and f.ends_with(".json"):
			out.append(dir.path_join(f))
	return out


## Combines two histories of the same player. Pure; commutative and idempotent for the shared part (`runs`). `a` is this
## computer's: its account and open series are kept (less any series that `b` already recorded).
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := empty()
	out["account"] = String(a.get("account", "")) if String(a.get("account", "")) != "" else String(b.get("account", ""))
	var by_id := {}
	for src in [a.get("runs", []), b.get("runs", [])]:
		for r in src:
			if not (r is Dictionary) or not r.has("id"):
				continue
			var id := String(r["id"])
			if not by_id.has(id) or _newer(r, by_id[id]):
				by_id[id] = r
	var rows: Array = by_id.values()
	rows.sort_custom(_before)
	while rows.size() > MAX_RUNS:
		rows.pop_front()
	out["runs"] = rows.map(func(r): return (r as Dictionary).duplicate(true))
	var open: Dictionary = a.get("open", {})
	for k in open:
		if not by_id.has("s:" + String(k)):
			out["open"][k] = (open[k] as Dictionary).duplicate(true) if open[k] is Dictionary else open[k]
	return out


## True when record `p` replaces record `q` of the same id: the later one; then the one that names its opponent (this
## computer's own over the cloud's anonymous copy); then by content, so the choice never depends on which side it came
## from.
static func _newer(p: Dictionary, q: Dictionary) -> bool:
	if int(p.get("t", 0)) != int(q.get("t", 0)):
		return int(p.get("t", 0)) > int(q.get("t", 0))
	if _named(p) != _named(q):
		return _named(p)
	# The same run copied by a build from before the room cards (14 Dec 2026, #30) lost them: the copy with them wins.
	if _has_arts(p) != _has_arts(q):
		return _has_arts(p)
	return JSON.stringify(p, "", true) > JSON.stringify(q, "", true)


static func _has_arts(r: Dictionary) -> bool:
	return r.get("arts") is Array and not (r["arts"] as Array).is_empty()


static func _named(r: Dictionary) -> bool:
	return String(r.get("kind", "")) == KIND_SERIES and not String(r.get("opp", "")) in ["", OPPONENT]


## Oldest first; records of the same second by id.
static func _before(p, q) -> bool:
	if int(p["t"]) != int(q["t"]):
		return int(p["t"]) < int(q["t"])
	return String(p["id"]) < String(q["id"])


## The part of a history shared between computers (the cloud copy): the records only, opponents unnamed (unless
## SHARE_OPPONENT_NAMES).
static func shared(data: Dictionary) -> Dictionary:
	var rows: Array = []
	for r in data.get("runs", []):
		if r is Dictionary and String(r.get("kind", "")) == KIND_SERIES and not SHARE_OPPONENT_NAMES:
			var c: Dictionary = r.duplicate(true)
			c["opp"] = OPPONENT
			c["title"] = "vs " + OPPONENT
			rows.append(c)
		else:
			rows.append(r)
	return {"version": VERSION, "runs": rows}


## Stable signature of the shared part, whatever order its records are listed in.
static func signature(data: Dictionary) -> String:
	var rows: Array = (shared(data)["runs"] as Array).duplicate()
	rows.sort_custom(func(p, q): return String(p.get("id", "")) < String(q.get("id", "")))
	return JSON.stringify({"version": VERSION, "runs": rows}, "", true).sha256_text()


## Replaces the active history (after a cloud merge) and saves it.
static func replace(data: Dictionary) -> void:
	_cache = sanitize(data)
	save()


## Every record, newest first.
static func runs() -> Array:
	var out: Array = (load_data()["runs"] as Array).duplicate()
	out.reverse()
	return out


## The records of filter `f` ("all", "campaign" or "series"), newest first.
static func filtered(f: String, list: Array = []) -> Array:
	var src := list if not list.is_empty() else runs()
	if f == KIND_CAMPAIGN or f == KIND_SERIES:
		return src.filter(func(r): return String(r["kind"]) == f)
	return src


## The record with id `id`, or {}.
static func find(id: String) -> Dictionary:
	for r in load_data()["runs"]:
		if String(r["id"]) == id:
			return r
	return {}


## Adds record `r` (sanitised; a record whose id is already kept is not added again). The oldest records beyond
## MAX_RUNS are dropped. Returns true when it was added.
static func add(r: Dictionary) -> bool:
	var row := _record(r)
	if row.is_empty():
		return false
	var data := load_data()
	for old in data["runs"]:
		if String(old["id"]) == String(row["id"]):
			return false
	data["runs"].append(row)
	(data["runs"] as Array).sort_custom(func(a, b): return int(a["t"]) < int(b["t"]))
	while (data["runs"] as Array).size() > MAX_RUNS:
		(data["runs"] as Array).pop_front()
	data["open"].erase(String(row["id"]).trim_prefix("s:"))
	save()
	return true


## The lifetime box's figures over records `list` (the screen passes every record): {"runs", "victories", "win_rate" (whole percent),
## "best_floor" (the furthest floor of a campaign run, 0 for none), "gems" (earned in all)}.
static func lifetime(list: Array) -> Dictionary:
	var src := list
	var wins := 0
	var best := 0
	var gems := 0
	for r in src:
		if String(r["result"]) == "victory":
			wins += 1
		if String(r["kind"]) == KIND_CAMPAIGN:
			best = maxi(best, int(r["floor"]))
		gems += int(r["gems"])
	var n := src.size()
	return {"runs": n, "victories": wins, "win_rate": int(round(100.0 * wins / n)) if n > 0 else 0,
		"best_floor": best, "gems": gems}


# ------------------------------------------------------------------ campaign

## The record of campaign run `run` ending as `result` ("victory", "defeat" or "abandoned"). Gems: what the run pays
## in all (banked so far plus still owed: CampaignRun.owed_gems, the spare gold of a run that ended included).
static func campaign_record(run: CampaignRun, result: String) -> Dictionary:
	var path: Array = []
	var arts: Array = []
	var elites := 0
	for id in run.visited:
		var k := String(run.room(int(id))["kind"])
		path.append(k)
		arts.append(room_art(run, int(id)))
		if k == "elite":
			elites += 1
	var foe := ""
	if result == "defeat" and run.current != -1:
		path.append(String(run.room(run.current)["kind"]))
		arts.append(room_art(run, run.current))
		foe = run.enemy_name(run.current)
	var boss := ""
	if run.map.has("boss"):
		boss = run.enemy_name(int(run.map["boss"]))
	return {"id": "c:%s:%d" % [run.seed_code, run.started_at], "kind": KIND_CAMPAIGN, "result": result,
		"t": int(Time.get_unix_time_from_system()), "secs": run.played_secs(), "title": CampaignRun.TITLE,
		"gems": run.gems_banked + run.owed_gems(), "deck": run.deck.duplicate(), "upgrades": run.upgrades.duplicate(true),
		"seed": run.seed_code, "floor": run.reached_floor(), "floors": run.floors(), "hp": run.hp, "max_hp": run.max_hp,
		"elites": elites, "path": path, "arts": arts, "boss": boss, "foe": foe}


## The card room `id` of run `run` showed on the map (its "art": a fight's deck card), or -1 for a room without one (a ?
## or rest room shows its own card back).
static func room_art(run: CampaignRun, id: int) -> int:
	var r := run.room(id)
	if String(r.get("kind", "")) in ["unknown", "rest"]:
		return -1
	var a = r.get("art", -1)
	return int(a) if (a is int or a is float) and int(a) > 0 else -1


## Records campaign run `run` as `result` ("victory", "defeat", "abandoned"; "" reads the run's state: won or lost). A
## run without a deck yet (left at its opening draft) is not recorded: nothing was played. Returns true when added.
static func record_campaign(run: CampaignRun, result: String = "") -> bool:
	if run == null or run.deck.is_empty():
		return false
	var res := result
	if res == "":
		res = "victory" if run.state == "won" else ("defeat" if run.state == "lost" else "abandoned")
	return add(campaign_record(run, res))


# ------------------------------------------------------------------ series

## True when series view `v` (Series.view_for of the local seat) is one the history records: a series against a person
## (LAN, Steam) or against the bot when it pays this seat gems; never the campaign, the tutorial, a
## spectator or bot practice.
static func records_series(v: Dictionary) -> bool:
	if v.is_empty() or bool(v.get("spectator", false)) or v.has("campaign") or v.has("tutorial"):
		return false
	var mode := String(v.get("mode", ""))
	if mode in PERSON_MODES:
		return true
	return mode == "bot" and SeriesGems.pays_view(v)


## The key a series' record and its open entry go by: its save id (both seats of an online series share it), else its
## telemetry id.
static func series_key(v: Dictionary) -> String:
	var sid := String(v.get("save_id", ""))
	if sid == "":
		var tel = v.get("tel_ids", {})
		sid = String(tel.get("series", "")) if tel is Dictionary else ""
	return sid


## The reward kinds of reward log lines `taken` (Series' "Drafted X", "Removed Y" ...), in order.
static func events_of(taken: Array) -> Array:
	var out: Array = []
	for line in taken:
		var s := String(line)
		for pair in EVENT_PREFIXES:
			if s.begins_with(String(pair[0])):
				out.append(String(pair[1]))
				break
	return out


## The record of the series in view `v` for its local seat. `secs`: the time played in this session (the open entry
## adds earlier sessions'); `left`: the player forfeited and left (an abandoned series, whatever the view's stage);
## `deck_fallback`: the seat's deck entries when `v` has none (a view mid-game).
static func series_record(v: Dictionary, secs: int = 0, left: bool = false, deck_fallback: Array = []) -> Dictionary:
	var me := clampi(int(v.get("you", 0)), 0, 1)
	var them := 1 - me
	var names: Array = v.get("names", ["", ""])
	var scores: Array = v.get("scores", [0, 0])
	var history: Array = v.get("history", [])
	var key := series_key(v)
	var open: Dictionary = (load_data()["open"] as Dictionary).get(key, {})
	var evs: Dictionary = open.get("events", {})
	var forfeit := int(v.get("forfeit_by", -1))
	var over := String(v.get("stage", "")) == Series.STAGE_OVER
	var result := "abandoned"
	if forfeit == them:
		result = "victory"
	elif forfeit == -1 and over and not left:
		result = "victory" if int(scores[me]) > int(scores[them]) else "defeat"
	var games: Array = []
	var opp_cards := {}
	for h in history:
		if not (h is Dictionary):
			continue
		var hp: Array = h.get("hp", [0, 0])
		var mvp: Array = h.get("mvp", [-1, -1])
		if mvp.size() == 2 and int(mvp[them]) > 0:
			opp_cards[int(mvp[them])] = int(opp_cards.get(int(mvp[them]), 0)) + 1
		games.append({"won": int(h.get("winner", -1)) == me, "hp": [int(hp[me]), int(hp[them])] if hp.size() == 2 else [0, 0],
			"turns": int(h.get("turns", 0)), "mvp": int(mvp[me]) if mvp.size() == 2 else -1,
			"events": evs.get(str(int(h.get("game", 0))), []), "forfeit": bool(h.get("forfeit", false))})
	var art := -1
	var art_n := 0
	for id in opp_cards:
		if int(opp_cards[id]) > art_n:
			art = int(id)
			art_n = int(opp_cards[id])
	var entries: Array = v["deck"] if v.get("deck") is Array and not (v["deck"] as Array).is_empty() else deck_fallback
	var deck: Array = []
	var ups: Array = []
	for e in entries:
		if e is Dictionary and e.has("id"):
			deck.append(int(e["id"]))
			ups.append((e.get("upgrades", []) as Array).duplicate() if e.get("upgrades") is Array else [])
	var gems := SeriesGems.earned(history, me) if SeriesGems.pays_view(v) else 0
	var deck_name := "Draft deck" if String(v.get("deck_mode", "")) == "draft" else String(v.get("deck_name", ""))
	return {"id": "s:" + key, "kind": KIND_SERIES, "result": result, "t": int(Time.get_unix_time_from_system()),
		"secs": int(open.get("secs", 0)) + maxi(0, secs), "title": "vs " + String(names[them]), "gems": gems,
		"deck": deck, "upgrades": ups, "opp": String(names[them]), "mode": String(v.get("mode", "")),
		"best_of": int(v.get("best_of", 1)), "score": [int(scores[me]), int(scores[them])], "art": art,
		"deck_name": deck_name, "games": games}


## Records the series in view `v` (records_series must hold; a series with no game finished is not recorded). Returns
## true when added.
static func record_series(v: Dictionary, secs: int = 0, left: bool = false, deck_fallback: Array = []) -> bool:
	if not records_series(v) or (v.get("history", []) as Array).is_empty() or series_key(v) == "":
		return false
	return add(series_record(v, secs, left, deck_fallback))


## Notes reward log lines `taken` of game `game_no` of open series `key` (kept until the series is recorded).
static func note_events(key: String, game_no: int, taken: Array) -> void:
	if key == "":
		return
	var e := _open_entry(key)
	(e["events"] as Dictionary)[str(game_no)] = events_of(taken).slice(0, MAX_EVENTS)
	save()


## Adds `secs` seconds played to open series `key`.
static func note_time(key: String, secs: int) -> void:
	if key == "" or secs <= 0:
		return
	var e := _open_entry(key)
	e["secs"] = int(e["secs"]) + secs
	save()


static func _open_entry(key: String) -> Dictionary:
	var open: Dictionary = load_data()["open"]
	if not open.has(key):
		open[key] = {"secs": 0, "events": {}, "t": 0}
	open[key]["t"] = int(Time.get_unix_time_from_system())
	while open.size() > MAX_OPEN:
		var oldest := ""
		for k in open:
			if k != key and (oldest == "" or int(open[k]["t"]) < int(open[oldest]["t"])):
				oldest = k
		open.erase(oldest)
	return open[key]


## A saved series about to be deleted (thrown away from the saved games, or replaced by a new series of its kind):
## recorded as abandoned when it is one the history keeps and a game of it was finished. Returns true when added.
static func record_abandoned_save(id: String) -> bool:
	var p := "%s/%s.json" % [SeriesStore.DIR, id]
	if not FileAccess.file_exists(p):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not Series.is_valid_save(d) or String(d["stage"]) == Series.STAGE_OVER:
		return false
	var s := Series.from_save(d)
	if s == null:
		return false
	return record_series(s.view_for(0), 0, true)


# ------------------------------------------------------------------ text for the screen

## "9 Dec 2026" for Unix time `t` (local time).
static func date_text(t: int) -> String:
	if t <= 0:
		return ""
	var d := Time.get_datetime_dict_from_unix_time(t + _tz_offset())
	return "%d %s %d" % [int(d["day"]), MONTHS[clampi(int(d["month"]), 1, 12) - 1], int(d["year"])]


static func _tz_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## "42 min", "1 h 5 min" for `secs` seconds (at least a minute).
static func duration_text(secs: int) -> String:
	var m := maxi(1, int(round(secs / 60.0)))
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [m / 60, m % 60]


## The record's kind as the list and the hero name it: "Campaign" or "Duel series".
static func kind_text(r: Dictionary) -> String:
	return "Campaign" if String(r["kind"]) == KIND_CAMPAIGN else "Duel series"


## The line under the hero's VICTORY / DEFEAT: the boss beaten, the enemy that ended the run, the series winner and the
## score; "" for an abandoned record.
static func subline(r: Dictionary) -> String:
	var res := String(r["result"])
	if res == "abandoned":
		return ""
	if String(r["kind"]) == KIND_CAMPAIGN:
		if res == "victory":
			return "%s defeated" % String(r["boss"]) if String(r["boss"]) != "" else ""
		return "Fell to %s" % String(r["foe"]) if String(r["foe"]) != "" else ""
	var games: Array = r["games"]
	if res == "victory" and not games.is_empty() and bool(games[-1]["forfeit"]):
		return "%s left" % String(r["opp"])
	var sc: Array = r["score"]
	var a := maxi(int(sc[0]), int(sc[1]))
	var b := mini(int(sc[0]), int(sc[1]))
	return "%s %d — %d" % ["You win" if res == "victory" else "%s wins" % String(r["opp"]), a, b]


# ------------------------------------------------------------------ validation

## A clean history from any parsed JSON: every record typed, bounded and copied; malformed records dropped.
static func sanitize(d) -> Dictionary:
	var out := empty()
	if not (d is Dictionary):
		return out
	out["account"] = _hex32(d.get("account", ""))
	var rows: Array = []
	var seen := {}
	if d.get("runs") is Array:
		var src: Array = d["runs"]
		if src.size() > MAX_SCAN:
			src = src.slice(src.size() - MAX_SCAN)   # records are kept oldest first: the newest are at the end
		for x in src:
			var row := _record(x)
			if not row.is_empty() and not seen.has(row["id"]):
				seen[row["id"]] = true
				rows.append(row)
	rows.sort_custom(func(a, b): return int(a["t"]) < int(b["t"]))
	while rows.size() > MAX_RUNS:
		rows.pop_front()
	out["runs"] = rows
	if d.get("open") is Dictionary:
		for k in d["open"]:
			var e = d["open"][k]
			if out["open"].size() >= MAX_OPEN or not (e is Dictionary) or String(k).length() > 64:
				continue
			var evs := {}
			if e.get("events") is Dictionary:
				for g in e["events"]:
					if str(g).is_valid_int() and evs.size() < MAX_GAMES:
						evs[str(int(str(g)))] = _kinds(e["events"][g], EVENT_KINDS, MAX_EVENTS)
			out["open"][String(k)] = {"secs": _int(e.get("secs", 0), 0, 2592000), "events": evs,
				"t": _int(e.get("t", 0), 0, 4102444800)}
	return out


## A clean copy of record `x`, or {} when it is not one.
static func _record(x) -> Dictionary:
	if not (x is Dictionary):
		return {}
	var id := _text(x.get("id", ""), 80)
	var kind := String(x.get("kind", "")) if x.get("kind") is String else ""
	var result := String(x.get("result", "")) if x.get("result") is String else ""
	if id == "" or not (kind in KINDS) or not (result in RESULTS):
		return {}
	var deck: Array = []
	if x.get("deck") is Array:
		for c in x["deck"]:
			if (c is int or c is float) and deck.size() < MAX_DECK:
				deck.append(int(c))
	var ups: Array = []
	if x.get("upgrades") is Array:
		for u in x["upgrades"]:
			if ups.size() >= deck.size():
				break
			var keys: Array = []
			if u is Array:
				for k in u:
					if k is String and keys.size() < 8:
						keys.append(String(k).substr(0, 40))
			ups.append(keys)
	var r := {"id": id, "kind": kind, "result": result, "t": _int(x.get("t", 0), 0, 4102444800),
		"secs": _int(x.get("secs", 0), 0, 2592000), "title": _text(x.get("title", ""), 60),
		"gems": _int(x.get("gems", 0), 0, 10000000), "deck": deck, "upgrades": ups}
	if kind == KIND_CAMPAIGN:
		r["seed"] = _text(x.get("seed", ""), 12)
		r["floors"] = _int(x.get("floors", 12), 1, 99)
		r["floor"] = _int(x.get("floor", 0), 0, int(r["floors"]))
		r["max_hp"] = _int(x.get("max_hp", 60), 1, 9999)
		r["hp"] = _int(x.get("hp", 0), 0, int(r["max_hp"]))
		r["elites"] = _int(x.get("elites", 0), 0, 99)
		r["path"] = _kinds(x.get("path", []), ROOM_KINDS, MAX_PATH)
		r["arts"] = _arts(x.get("arts", []), (r["path"] as Array).size())
		r["boss"] = _text(x.get("boss", ""), 60)
		r["foe"] = _text(x.get("foe", ""), 60)
	else:
		r["opp"] = _text(x.get("opp", ""), 40)
		r["mode"] = String(x.get("mode", "")) if String(x.get("mode", "")) in PERSON_MODES + ["bot"] else "lan"
		r["best_of"] = _int(x.get("best_of", 1), 1, 15)
		var sc := [0, 0]
		if x.get("score") is Array and (x["score"] as Array).size() == 2:
			sc = [_int(x["score"][0], 0, 99), _int(x["score"][1], 0, 99)]
		r["score"] = sc
		r["art"] = _int(x.get("art", -1), -1, 1000000) if (x.get("art") is int or x.get("art") is float) else -1
		r["deck_name"] = _text(x.get("deck_name", ""), 64)
		var games: Array = []
		if x.get("games") is Array:
			for g in x["games"]:
				if not (g is Dictionary) or games.size() >= MAX_GAMES:
					continue
				var hp := [0, 0]
				if g.get("hp") is Array and (g["hp"] as Array).size() == 2:
					hp = [_int(g["hp"][0], 0, 9999), _int(g["hp"][1], 0, 9999)]
				var mvp = g.get("mvp", -1)
				games.append({"won": bool(g.get("won", false)) if g.get("won") is bool else false, "hp": hp,
					"turns": _int(g.get("turns", 0), 0, 10000), "mvp": int(mvp) if (mvp is int or mvp is float) and int(mvp) > 0 else -1,
					"events": _kinds(g.get("events", []), EVENT_KINDS, MAX_EVENTS),
					"forfeit": bool(g.get("forfeit", false)) if g.get("forfeit") is bool else false})
		r["games"] = games
	return r


## A record's room cards (`arts`): one whole card id (or -1) per room of its path of `n` rooms; anything else (an older
## record without them, a list of the wrong length, garbage) is [] so no room shows a wrong card.
static func _arts(v, n: int) -> Array:
	if not (v is Array) or (v as Array).size() != n:
		return []
	var out: Array = []
	for a in v:
		out.append(clampi(int(a), -1, 1000000) if (a is int or a is float) and int(a) > 0 else -1)
	return out


static func _kinds(v, allowed: Array, cap: int) -> Array:
	var out: Array = []
	if v is Array:
		for k in v:
			if k is String and String(k) in allowed and out.size() < cap:
				out.append(String(k))
	return out


static func _int(v, lo: int, hi: int) -> int:
	return clampi(int(v), lo, hi) if (v is int or v is float) else lo


static func _text(v, n: int) -> String:
	return String(v).substr(0, n) if v is String else ""


## A Steam-ID hash (32 lowercase hex), else "".
static func _hex32(v) -> String:
	if not (v is String) or String(v).length() != 32:
		return ""
	for ch in String(v):
		if not ch in "0123456789abcdef":
			return ""
	return String(v)


# ------------------------------------------------------------------ the game screen's recorder

## Watches the views of one game screen and records its series in the history (GameScreen: `see` on every view, `sent`
## on every command, `close` when the screen goes). Reads only; play never depends on it.
class Tracker:
	extends RefCounted

	## The key of the series being watched ("" before a recorded series' first view).
	var key := ""
	## True once the series was recorded (by its last view, or as the player left).
	var done := false
	## The player sent a forfeit (Leave series / Forfeit and leave).
	var forfeited := false
	## Clock in ms (tests inject a fake one).
	var now_ms: Callable = func() -> int: return Time.get_ticks_msec()
	var _since := 0
	var _last: Dictionary = {}
	var _deck: Array = []
	var _taken := {}

	## A view arrived: notes the game's rewards and the deck; records the series once its view shows it over.
	func see(v: Dictionary) -> void:
		if not RunHistory.records_series(v):
			return
		var k := RunHistory.series_key(v)
		if k == "":
			return
		if k != key:
			_flush()
			key = k
			done = false
			forfeited = false
			_taken = {}
			_deck = []
			_since = int(now_ms.call())
		_last = v
		if v.get("deck") is Array and not (v["deck"] as Array).is_empty():
			_deck = v["deck"]
		var r = v.get("rewards", null)
		if r is Dictionary and r.get("taken") is Array and not (r["taken"] as Array).is_empty():
			var g := int(v.get("game_no", 0))
			var n := (r["taken"] as Array).size()
			if int(_taken.get(g, 0)) != n:
				_taken[g] = n
				RunHistory.note_events(key, g, r["taken"])
		if not done and String(v.get("stage", "")) == Series.STAGE_OVER:
			done = RunHistory.record_series(v, _elapsed(), false, _deck)

	## A command was sent: a forfeit marks the series as left by the player.
	func sent(cmd: Dictionary) -> void:
		if String(cmd.get("t", "")) == "forfeit_series":
			forfeited = true

	## The screen is going: a series the player forfeited is recorded as abandoned (its last view); one that goes on
	## later (saved) keeps the time played for its record.
	func close() -> void:
		if key == "" or done:
			return
		if forfeited and not _last.is_empty():
			done = RunHistory.record_series(_last, _elapsed(), true, _deck)
			if done:
				return
		_flush()

	func _elapsed() -> int:
		return maxi(0, int(now_ms.call()) - _since) / 1000

	func _flush() -> void:
		if key != "" and not done:
			RunHistory.note_time(key, _elapsed())
		_since = int(now_ms.call())
