class_name CampaignRun
extends RefCounted
## One single-player campaign run (owner, 8 Dec 2026; design/campaign-mode.md): its seed, the player's deck,
## HP and gold, the map and where the player stands on it. Saved after every room (`save`), so Continue resumes
## it on the map.
##
## Every random choice of the run comes from its seed (owner, 8 Dec 2026: "two players can try the same run
## multiple times"): the map and its rooms' encounters (CampaignMap), and the seed of each room's Series (the
## draft's offers, the fight's shuffles, the reward and card offers), derived from the run's seed and the room.
## The bot's play is its own thinking and is not part of the seed.
##
## Flow: "draft" (owner, 10 Dec 2026: a new run opens on the map, standing on the Draft node; no room can be entered
## (`reachable()` is empty) until the Draft node is clicked and the opening draft, a Series with series_config("draft"),
## is confirmed) -> "map" (choose a room among `reachable()`; a fight or a rest is a Series with series_config(room),
## applied with `finish_room`; a ? room pays at once with `finish_unknown`) -> "won" (the boss is beaten) or "lost" (a
## fight is lost).

## Where runs are saved (one at a time): a folder under the series saves (SeriesStore.DIR picks the test, dev
## or player folder), never listed as a series.
const FILE := "campaign/run.json"
## Seed codes: 8 characters with no look-alikes (no 0 / O, 1 / I / L), shown as two groups of four.
const SEED_ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const SEED_LEN := 8
## The run's title (the map's heading).
const TITLE := "The Cartographer's Road"
## The save's format. 1: the fights' encounters are Structure decks (room "deck": an index into
## data/starter_decks.json). 2 (owner, 9 Dec 2026, batch 4): campaign decks (room "deck_id", CampaignDecks), and the
## run's gems. A version 1 save still loads and plays: its rooms keep their Structure decks, its gems start at 0.
const SAVE_VERSION := 2
## The player's max HP when neither the campaign settings nor a save give one.
const MAX_HP_FALLBACK := 60
## Where new runs draw their enemy decks from (a test hook: a fixture file).
static var decks_path := CampaignDecks.PATH

## The seed code (what players share) and the number every random choice is drawn from.
var seed_code: String = ""
var seed_value: int = 0
## "draft", "map", "won" or "lost".
var state: String = "draft"
## The player's deck (card ids) and each copy's upgrades (parallel), HP and gold.
var deck: Array = []
var upgrades: Array = []
var hp: int = MAX_HP_FALLBACK
var max_hp: int = MAX_HP_FALLBACK
var gold: int = 0
## Gems earned so far: GemBank.amount of each fight won ("combat", "elite", "boss") and each rest or ? room visited
## ("rest", "unknown"). Never shown during the run; paid into GemBank when the run ends, won or lost (main.gd, the
## post-game screen), and whenever the player leaves the run: to the main menu, quitting, abandoning it (bank_gems,
## abandon_saved). `gems_banked` counts what is already in GemBank, so nothing is paid twice.
var gems: int = 0
## The share of the run's gems already banked (saved with the run).
var gems_banked: int = 0
## True once the run's gems have been handed to GemBank (or to the post-game screen that pays them). Not saved: a run
## that has ended is no longer saved.
var gems_paid := false


## The map (CampaignMap.generate) and the room the player stands on (-1: before the first floor).
var map: Dictionary = {}
var position: int = -1
## The rooms done, in order; the last one done (the map burns it once, then clears this).
var visited: Array = []
var just_done: int = -1
## The room being played (a fight or a rest under way; -1: none). Never saved: a duel left midway ends the run, its
## rewards or a rest left midway are finished first (owner, 9 Dec 2026; design/campaign-mode.md "Leaving a room").
var current: int = -1
## The campaign settings (data/mode_config.json "campaign").
var cfg: Dictionary = {}
## Game history (owner, 10 Dec 2026 b, #13; RunHistory): when the run began (Unix seconds; 0 for a run saved before
## it) and the seconds played in earlier sessions (saved); `_clock_ms` is when this session's share began.
var started_at: int = 0
var play_secs: int = 0
var _clock_ms: int = Time.get_ticks_msec()


## Seconds the run has been played: the earlier sessions' and this one's so far.
func played_secs() -> int:
	return play_secs + int(maxi(0, Time.get_ticks_msec() - _clock_ms) / 1000.0)


## A new run from seed code `code` (a random one when empty or unreadable).
static func create(code: String = "") -> CampaignRun:
	var run := CampaignRun.new()
	run.cfg = settings()
	run.seed_code = normalise_code(code)
	if run.seed_code == "":
		run.seed_code = random_code()
	run.seed_value = code_value(run.seed_code)
	run.max_hp = int(run.cfg.get("max_hp", MAX_HP_FALLBACK))
	run.hp = run.max_hp
	run.gold = int(run.cfg.get("start_gold", 0))
	run.started_at = int(Time.get_unix_time_from_system())
	CardDB.ensure_loaded()
	run.map = CampaignMap.generate(run.derive("map"), run.cfg.get("map", {}), Series.load_starters(),
		CampaignDecks.load_all(decks_path))
	return run


## The cards the opening draft gives with campaign settings `c` (its "draft" block): the picks of every category of its
## "quota" plus the basic unit's "basic_copies" (owner, 10 Dec 2026: 3 units, 2 spells, 2 traps, 1 power, then 4 basics).
static func draft_size(c: Dictionary) -> int:
	var d: Dictionary = c.get("draft", {})
	var n := int(d.get("basic_copies", 0))
	var q = d.get("quota", {})
	if q is Dictionary:
		for k in q:
			n += int(q[k])
	return n


## True while the run waits for its opening draft (the map's Draft node is the only way on).
func drafting() -> bool:
	return state == "draft"


## The campaign settings (data/mode_config.json "campaign").
static func settings() -> Dictionary:
	var c = Series.load_mode_config().get("campaign", {})
	return c if c is Dictionary else {}


## A random seed code.
static func random_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var out := ""
	for i in SEED_LEN:
		out += SEED_ALPHABET[rng.randi_range(0, SEED_ALPHABET.length() - 1)]
	return out


## `code` as a seed code (upper case, anything outside SEED_ALPHABET such as spaces and the dash dropped), or ""
## when it holds no valid character.
static func normalise_code(code: String) -> String:
	var out := ""
	for ch in code.to_upper():
		if SEED_ALPHABET.contains(ch):
			out += ch
	return out.substr(0, SEED_LEN)


## The seed code as shown: "ABCD-EFGH".
static func pretty_code(code: String) -> String:
	if code.length() <= 4:
		return code
	return code.substr(0, 4) + "-" + code.substr(4)


## The number seed code `code` stands for.
static func code_value(code: String) -> int:
	return int(hash(code) & 0x7fffffff)


## A seed for one use of the run (`what`: "map", "draft", "room:12", ...): the same run always gives the same.
func derive(what: String) -> int:
	return int(hash("%d|%s" % [seed_value, what]) & 0x7fffffff)


# ---------------------------------------------------------------- the map

## The room with id `id`.
func room(id: int) -> Dictionary:
	return map["rooms"][id]


## The floor the player stands on (0 before the first; the boss's floor is `floors()` + 1).
func floor_no() -> int:
	return 0 if position == -1 else int(room(position)["tier"]) + 1


## The floors before the boss.
func floors() -> int:
	return int(map.get("tiers", 12))


## The floor the run reached: the floor of the fight that lost it (while that room is still `current`), else the
## player's floor; never past the last floor (the boss counts as the last).
func reached_floor() -> int:
	var f := floor_no()
	if state == "lost" and current != -1:
		f = int(room(current)["tier"]) + 1
	return clampi(f, 0, floors())


## The enemy deck of fight room `id` (owner, 9 Dec 2026, batch 4): {"name", "main", "extra", "main_card"}. A room of a
## current run names a campaign deck ("deck_id", CampaignDecks); a room of a run saved before them a Structure deck
## (its index, "deck"). A campaign deck missing from the file (renamed in an update) is replaced by one of the same
## floor and kind, drawn from the run's seed. {} for a room without a fight.
func enemy(id: int) -> Dictionary:
	var r := room(id)
	if not (String(r["kind"]) in ["combat", "elite", "boss"]):
		return {}
	var did := String(r.get("deck_id", ""))
	if did != "":
		var all := CampaignDecks.load_all(decks_path)
		var dk := CampaignDecks.by_id(all, did)
		if dk.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = derive("deck:%d" % id)
			dk = CampaignDecks.pick(all, int(r["tier"]) + 1, String(r["kind"]), rng)
		if not dk.is_empty():
			return {"name": String(dk["name"]), "main": (dk["main"] as Array).duplicate(),
				"extra": (dk["extra"] as Array).duplicate(), "main_card": int(r.get("art", dk["main_card"]))}
	var starters := Series.load_starters()
	var st: Dictionary = starters[clampi(int(r.get("deck", 0)), 0, starters.size() - 1)]
	return {"name": String(st["name"]), "main": (st["main"] as Array).duplicate(), "extra": (st["extra"] as Array).duplicate(),
		"main_card": int(r.get("art", -1))}


## The name of fight room `id`'s enemy ("" for a room without a fight).
func enemy_name(id: int) -> String:
	return String(enemy(id).get("name", ""))


## The rooms the player may enter next.
func reachable() -> Array:
	if state != "map":
		return []
	if position == -1:
		return CampaignMap.floor_ids(map, 0)
	return (room(position)["links"] as Array).map(func(i): return int(i))


## True for a room left behind: on a floor already passed (or the player's own floor) and not visited.
func is_passed(id: int) -> bool:
	return position != -1 and int(room(id)["tier"]) <= int(room(position)["tier"]) and not (id in visited)


## Starts room `id` (it must be reachable): a fight or a rest starts a Series (series_config); a ? room is
## finished at once (finish_unknown). Returns false when the room cannot be entered.
func enter(id: int) -> bool:
	if not (id in reachable()):
		return false
	current = id
	return true


## The Series settings of the run's draft ("draft") or of room `room_id` (a fight or a rest).
func series_config(kind: String, room_id: int = -1) -> Dictionary:
	var base := {"best_of": 1, "names": ["Player", "Bot"], "mode": "campaign", "draft_bonus_cards": [],
		"reward_costs": cfg.get("reward_costs", {}).duplicate()}
	# "seed": the run's seed code, shown as a line in the in-game menu (owner, 9 Dec 2026).
	var c := {"kind": kind, "max_hp": max_hp, "hp": hp, "gold": gold, "floor": floor_no(), "floors": floors(), "seed": seed_code}
	match kind:
		"draft":
			base["seed"] = derive("draft")
			base["deck_mode"] = "draft"
			base["draft"] = (cfg.get("draft", {}) as Dictionary).duplicate(true)
		"rest":
			base["seed"] = derive("room:%d" % room_id)
			base["deck_mode"] = "starter"
			c["decks"] = [deck.duplicate(), []]
			c["upgrades"] = [upgrades.duplicate(true), []]
			c["rewards"] = (cfg.get("rest_rewards", ["duplicate", "upgrade", "heal"]) as Array).duplicate()
			# The rest site (owner, 10 Dec 2026 b, #10; design rest.png): Heal restores "rest_heal" HP (never past the max),
			# Duplicate and Upgrade copy or upgrade a card of the deck; each costs its "rest_costs" gold and is taken once
			# per visit ("once_each").
			var costs: Dictionary = (cfg.get("reward_costs", {}) as Dictionary).duplicate()
			costs.merge(cfg.get("rest_costs", {}) as Dictionary, true)
			costs.erase("_note")
			base["reward_costs"] = costs
			c["heal"] = int(cfg.get("rest_heal", 20))
			c["once_each"] = true
			c["room_kind"] = "rest"
			if room_id >= 0:
				c["floor"] = int(room(room_id)["tier"]) + 1
		_:
			var r := room(room_id)
			c["floor"] = int(r["tier"]) + 1
			var dk := enemy(room_id)
			var foe: Array = (dk["main"] + dk["extra"]).map(func(i): return int(i))
			base["seed"] = derive("room:%d" % room_id)
			base["deck_mode"] = "starter"
			base["names"] = ["Player", String(dk["name"])]
			c["kind"] = "combat"
			c["room_kind"] = String(r["kind"])
			c["boss"] = String(r["kind"]) == "boss"
			c["decks"] = [deck.duplicate(), foe]
			c["upgrades"] = [upgrades.duplicate(true), []]
			c["enemy_name"] = String(dk["name"])
			# Owner, 9 Dec 2026, batch 4: the enemy bot prioritises bringing out its deck's main card (BotBrain.star_card).
			c["enemy_main"] = int(dk.get("main_card", -1))
			# Owner, 9 Dec 2026, batch 4: elites start at 80 HP and bosses at 120 (cfg "enemy_hp"; regular fights 60).
			c["enemy_hp"] = int((cfg.get("enemy_hp", {}) as Dictionary).get(String(r["kind"]), cfg.get("max_hp", MAX_HP_FALLBACK)))
			c["earn"] = int((cfg.get("gold", {}) as Dictionary).get(String(r["kind"]), 0))
			c["rewards"] = (cfg.get("combat_rewards", ["claim", "draft", "remove"]) as Array).duplicate()
			c["spoils"] = spoils(foe, derive("spoils:%d" % room_id), int(dk["main_card"]))
	base["campaign_room"] = c
	return base


## The card offer after beating deck `foe` (owner, 9 Dec 2026, batch 4: "pick 1 of three card options, the main card
## from the deck (in the center) and then randomly pick two other cards from the deck (excluding basics)"): the deck's
## main card `main_card` in the middle and spoils_offer - 1 other distinct non-basic cards of the deck around it, drawn
## from `roll_seed`. With fewer cards the offer is shorter (the main card first of two; alone when it is the only one).
## Without a main card that can be offered (a Structure deck's room of an old save may show a card that is not), every
## card is drawn at random.
func spoils(foe: Array, roll_seed: int, main_card: int = -1) -> Array:
	# Owner, 9 Dec 2026, batch 4 (later): the other cards may be basics too ("both options can be a basic if they are
	# randomly picked"): drawn from every copy in the deck (a card with more copies is likelier), never the same card
	# twice, never the main card again.
	var copies := []
	for id in foe:
		var d := CardDB.get_def(int(id))
		if d.is_empty() or not CardOffers.is_offerable(int(id)):
			continue
		copies.append(int(id))
	var n := int(cfg.get("spoils_offer", 3))
	var main_ok := main_card > 0 and _offerable_spoil(main_card)
	if main_ok:
		copies = copies.filter(func(c): return int(c) != main_card)
		n -= 1
	var rng := RandomNumberGenerator.new()
	rng.seed = roll_seed
	var others := []
	while not copies.is_empty() and others.size() < n:
		var pick := int(copies[rng.randi_range(0, copies.size() - 1)])
		others.append(pick)
		copies = copies.filter(func(c): return int(c) != pick)
	if not main_ok:
		return others
	# The main card in the centre: half the others before it, the rest after.
	var half := int(others.size() / 2.0) if others.size() != 1 else 0
	return others.slice(0, half) + [main_card] + others.slice(half)


static func _offerable_spoil(id: int) -> bool:
	var d := CardDB.get_def(id)
	return not d.is_empty() and String(d["category"]) != "basic_unit" and CardOffers.is_offerable(id)


## Takes the result of the run's draft or of the room being played from its finished Series `s`: the deck, HP
## and gold carry on; a lost fight ends the run, the boss beaten wins it.
func finish_series(s: Series) -> void:
	var kind := String(s.campaign.get("kind", ""))
	if kind == "draft":
		deck = s.decks[0].duplicate()
		upgrades = s.deck_upgrades[0].duplicate(true)
		state = "map"
		return
	if current == -1:
		return
	hp = clampi(s.campaign_hp, 0, max_hp)
	if kind == "combat" and (s.game == null or s.game.winner != 0):
		state = "lost"
		return
	deck = s.decks[0].duplicate()
	upgrades = s.deck_upgrades[0].duplicate(true)
	gold = s.campaign_gold
	# Gems (owner, 9 Dec 2026, batch 4): a fight won pays its kind's ("combat", "elite", "boss"), a rest its own.
	var room_kind := String(s.campaign.get("room_kind", "combat" if kind == "combat" else "rest"))
	gems += GemBank.amount(room_kind)
	_arrive(current)
	if room_kind == "boss":
		state = "won"


## Finishes the ? room being played: it pays its gold (owner, 8 Dec 2026: for now "Reward unlocked" and 200
## gold; more kinds of room later). Returns the gold paid.
func finish_unknown() -> int:
	if current == -1:
		return 0
	var paid := int((cfg.get("gold", {}) as Dictionary).get("unknown", 200))
	gold += paid
	gems += GemBank.amount("unknown")
	_arrive(current)
	return paid


func _arrive(id: int) -> void:
	position = id
	visited.append(id)
	just_done = id
	current = -1


# ---------------------------------------------------------------- gems

## The gems the run pays when it ends, won or lost: those earned, plus GemBank.amount("spare_gold_gems") for each full
## GemBank.amount("spare_gold_per") gold left unspent.
func final_gems() -> int:
	var per := GemBank.amount("spare_gold_per", 100)
	return gems + (int(gold / float(per)) * GemBank.amount("spare_gold_gems", 20) if per > 0 else 0)


## The gems the run still owes: of a run that has ended, final_gems() (spare gold included); of one under way (being
## left), the gems earned so far; less what is already banked.
func owed_gems() -> int:
	var due := final_gems() if state in ["won", "lost"] else gems
	return maxi(0, due - gems_banked)


## Banks owed_gems() into GemBank with no screen. Returns the gems added.
##
## GemBank records what the run was paid in the same write as the gems; the run's own save is marked after it. A crash before
## the first write leaves the gems owed, and a crash between the two changes nothing (load_saved reads GemBank's record).
## Gems that could not be written stay owed; with `last` (the run ended, or its save is about to go) there is no later time
## to pay them, so they count for this session and go to disk with the next change of the total.
func bank_gems(last: bool = state in ["won", "lost"]) -> int:
	var key := _key(seed_code, started_at)
	var n := GemBank.pay_run(key, gems_banked + owed_gems(), gems_banked)
	gems_banked = maxi(gems_banked, GemBank.paid_to_run(key))
	if n == 0 and last and owed_gems() > 0:
		n = owed_gems()
		GemBank.add(n)
		gems_banked += n
	if n > 0:
		_store_banked()
	gems_paid = state in ["won", "lost"]
	return n


## What identifies a run on this install: one seed can be played again.
static func _key(code: String, started: int) -> String:
	return "%s:%d" % [code, started]


## Writes gems_banked into the saved run when it is this run's; nothing when no run is saved.
func _store_banked() -> void:
	var d: Variant = AtomicFile.read_json(path())
	if not (d is Dictionary) or _key(String(d.get("seed_code", "")), int(d.get("started_at", 0))) != _key(seed_code, started_at):
		return
	d["gems_banked"] = gems_banked
	AtomicFile.write_json(path(), d)


## Abandons the saved run (the menus' Abandon campaign, a new run over a saved one): banks the gems it earned, then
## deletes its save. Returns the gems added.
static func abandon_saved() -> int:
	var run := load_saved()
	var n := run.bank_gems(true) if run != null else 0
	RunHistory.record_campaign(run, "abandoned")
	delete_save()
	return n


# ---------------------------------------------------------------- saving

## The save as a Dictionary.
func to_save() -> Dictionary:
	return {"version": SAVE_VERSION, "seed_code": seed_code, "state": state, "deck": deck, "upgrades": upgrades, "hp": hp,
		"max_hp": max_hp, "gold": gold, "gems": gems, "gems_banked": gems_banked, "map": map, "position": position, "visited": visited, "just_done": just_done,
		"current": current, "saved_at": Time.get_datetime_string_from_system(), "started_at": started_at,
		"play_secs": played_secs()}


## A run from save `d`, or null when it is not one this version can read.
static func from_save(d: Variant) -> CampaignRun:
	if not (d is Dictionary) or not d.has("seed_code") or not d.has("map") or not (d["map"] is Dictionary):
		return null
	var run := CampaignRun.new()
	run.cfg = settings()
	run.seed_code = String(d["seed_code"])
	run.seed_value = code_value(run.seed_code)
	run.state = String(d.get("state", "map"))
	run.deck = (d.get("deck", []) as Array).map(func(i): return int(i))
	run.upgrades = d.get("upgrades", [])
	run.max_hp = int(d.get("max_hp", MAX_HP_FALLBACK))
	run.hp = clampi(int(d.get("hp", MAX_HP_FALLBACK)), 0, run.max_hp)   # #12 (owner, 10 Dec 2026 b): never above the max
	run.gold = int(d.get("gold", 0))
	run.gems = maxi(0, int(d.get("gems", 0)))       # version 1: no gems yet
	run.gems_banked = clampi(int(d.get("gems_banked", 0)), 0, run.gems)   # before 10 Dec 2026: none banked mid-run
	run.map = _ints(d["map"])
	run.position = int(d.get("position", -1))
	run.visited = (d.get("visited", []) as Array).map(func(i): return int(i))
	run.just_done = int(d.get("just_done", -1))
	run.current = -1                 # a room left unfinished is played again from the map
	run.started_at = maxi(0, int(d.get("started_at", 0)))   # before 10 Dec 2026 (b): not kept
	run.play_secs = maxi(0, int(d.get("play_secs", 0)))
	return run


## JSON numbers come back as floats: the map's ids, floors, rows, links and cards as ints again.
static func _ints(m: Dictionary) -> Dictionary:
	var out := m.duplicate(true)
	out["boss"] = int(out.get("boss", 0))
	out["tiers"] = int(out.get("tiers", 12))
	for r in out["rooms"]:
		for k in ["id", "tier", "lane", "deck", "art"]:
			r[k] = int(r.get(k, -1))
		r["deck_id"] = String(r.get("deck_id", ""))   # version 1: none (the room plays its Structure deck, "deck")
		r["links"] = (r.get("links", []) as Array).map(func(i): return int(i))
	return out


## The save file's path.
static func path() -> String:
	return "%s/%s" % [SeriesStore.DIR, FILE]


## Writes the run (a finished run removes its save instead).
func save() -> void:
	if state in ["won", "lost"]:
		delete_save()
		return
	DirAccess.make_dir_recursive_absolute(path().get_base_dir())
	if AtomicFile.write_json(path(), to_save()) != OK:
		push_warning("CampaignRun: cannot write %s" % path())


## The saved run, or null.
static func load_saved() -> CampaignRun:
	var run := from_save(AtomicFile.read_json(path()))
	if run != null:
		run.gems_banked = maxi(run.gems_banked, GemBank.paid_to_run(_key(run.seed_code, run.started_at)))
	return run


## True while a run is saved.
static func has_saved() -> bool:
	return load_saved() != null


## The saved run's summary for the menu ({} when none): {"floor", "floors", "hp", "max_hp", "gold", "seed",
## "saved_at"}.
static func saved_summary() -> Dictionary:
	var run := load_saved()
	if run == null:
		return {}
	return {"floor": run.floor_no(), "floors": run.floors(), "hp": run.hp, "max_hp": run.max_hp, "gold": run.gold,
		"seed": run.seed_code, "saved_at": String(AtomicFile.read_json(path()).get("saved_at", ""))}


## Removes the saved run.
static func delete_save() -> void:
	AtomicFile.remove(path())
