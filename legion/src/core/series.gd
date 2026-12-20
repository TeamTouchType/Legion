class_name Series
extends RefCounted
## Authority for a whole series: deck choice or draft (SeriesDraft), games, score, the rewards between games
## (SeriesRewards) and the loser's first-player choice. Wraps one MatchEngine per game. This class is the stage machine,
## the save and the seats' views; each game builds fresh card instances, so only the deck lists and the score carry
## forward. A room of a campaign run is a series too (see `campaign`).

signal changed
## Emitted whenever the series reaches a point where it can be saved (between games).
signal checkpoint

const STAGE_DECKS := "decks"
const STAGE_GAME := "game"
const STAGE_REWARDS := "rewards"
const STAGE_FIRST := "first_player"
const STAGE_OVER := "over"
## The deck modes a seat may take: a custom (or Structure) deck, or a draft.
const DECK_MODES := ["starter", "draft"]
## Longest card list a "custom_deck" command is even read for; the deck rules are DeckStore.validate.
const MAX_CUSTOM_DECK := 500
## Modes of older saves that can no longer be played: "local" was two people at one screen. Such a save is not valid
## (is_valid_save), and SeriesStore.list() deletes its file.
const RETIRED_MODES := ["local"]
## A series saved when rewards cost points (up to 4 a game) is converted on load: points x GOLD_PER_POINT.
const GOLD_PER_POINT := 100

# What the bot and the screens ask a series for, kept under the names they use.
const DRAFT_CATEGORIES := SeriesDraft.CATEGORIES
const EXTRA_CATEGORIES := CardOffers.EXTRA_CATEGORIES
const REWARD_TYPES := SeriesRewards.TYPES
const REWARD_COST_DEFAULTS := SeriesRewards.COST_DEFAULTS

## The settings: data/mode_config.json with setup()'s overrides.
var cfg: Dictionary = {}
var names: Array = ["Player 1", "Player 2"]
var stage: String = STAGE_DECKS
## Card ids per player, Main and Extra Deck in one list.
var decks: Array = [[], []]
## Per player, parallel to `decks[p]`: the upgrade keys (CardUpgrades) of each copy. Every change of a deck keeps the two
## in step (set_deck, append_card).
var deck_upgrades: Array = [[], []]
var deck_names: Array = ["", ""]
var deck_ready: Array = [false, false]
var scores: Array = [0, 0]
var game_no: int = 0
var game: MatchEngine
var last_loser: int = -1
var first_player: int = -1
## At the who-goes-first stage, true once the loser has chosen (`first_player` then holds the choice), and which seats
## have pressed Start next duel. The duel starts when both are true. The choice is saved; readiness is not (a resumed
## series asks both seats again).
var first_chosen: bool = false
var duel_ready: Array = [false, false]
## Each seat's Trap response prompt setting (EffectEngine.TRAP_PROMPT_*; "" until the seat's client sends it). Not saved:
## a client sends its own again whenever its view disagrees (a new game, a resumed series, a reconnect).
var trap_prompts: Array = ["", ""]
var rng := RandomNumberGenerator.new()
## Finished game summaries.
var history: Array = []
## Per seat, the opponent's cards it has seen in this series' games, as card id -> most copies seen in one game
## (MatchEngine.seen_ever), as a player would remember a deck.
var seen_cards: Array = [{}, {}]
var drafting := SeriesDraft.new()
var rewarding := SeriesRewards.new()
## The seats' draft and reward states (SeriesDraft.seats, SeriesRewards.seats).
var draft: Array:
	get:
		return drafting.seats
var rewards: Array:
	get:
		return rewarding.seats
## One room of a campaign run, from cfg "campaign_room": {"kind": "draft" | "combat" | "rest", ...}
## (CampaignRun.series_config), with "max_hp" and "heal" always filled in. Empty for every other series.
var campaign: Dictionary = {}
## The player's (seat 0's) HP and gold in a campaign room: HP after the fight (never above max_hp) or a heal, and the gold
## left after the rewards (the gold of the room's rewards is the run's).
var campaign_hp: int = 0
var campaign_gold: int = 0
var series_log: Array = []
## The player who abandoned the series, if any.
var forfeit_by: int = -1
## Identifies this series' save file.
var save_id: String = ""
## Platform ids (SteamIDs) bound to the seats, 0 for none.
var seat_ids: Array = [0, 0]
## Network token of seat 1, kept so a resumed series binds the same player.
var client_token: String = ""
var starters: Array = []
var _seed: int = 0
## Opaque random ids for telemetry: {"series": id, "game": id of the current duel}. Saved with the series and sent in views
## so both network seats report the same duel. Never drawn from `rng`.
var telemetry_ids: Dictionary = {}
## Optional telemetry observer (TelemetryCollector); it only reads.
var observer: Object = null
## Optional local statistics observer (StatsObserver); it only reads.
var stats_observer: Object = null


## Reports a series event to the observers, if any. No effect on play.
func note(kind: String, data: Dictionary) -> void:
	if observer != null:
		observer.on_series_event(self, kind, data)
	if stats_observer != null:
		stats_observer.on_series_event(self, kind, data)


## Adds a line to the series log both players read.
func log_line(text: String) -> void:
	series_log.append(text)


## A fresh random telemetry id (128 bits, hex).
static func new_telemetry_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


static func load_mode_config() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/mode_config.json"))


static func load_starters() -> Array:
	var decks_raw: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/starter_decks.json"))["decks"]
	for dk in decks_raw:
		# JSON numbers parse as floats; card ids are ints everywhere else.
		dk["main"] = dk["main"].map(func(i): return int(i))
		dk["extra"] = dk["extra"].map(func(i): return int(i))
	return decks_raw


# ---------------------------------------------------------------- cards and basic units

## The basic unit with this Type and Race, or -1.
static func basic_for(to_type: String, to_race: String) -> int:
	for d in CardDB.all():
		if d["category"] == "basic_unit" and d["type"] == to_type and d["race"] == to_race:
			return int(d["id"])
	return -1


## Every basic-unit Race, in card-database order (the Race choices of the basic-unit pickers).
static func basic_races() -> Array:
	var races := []
	for d in CardDB.all():
		if d["category"] == "basic_unit" and not (d["race"] in races):
			races.append(d["race"])
	return races


## The basic unit of the first Type and the first Race.
static func default_basic() -> int:
	var races := basic_races()
	for t in CardDB.ELEMENTS:
		for r in races:
			var id := basic_for(t, r)
			if id != -1:
				return id
	return -1


## "Basic Mage (Water)": basic-unit names do not carry their Type, so it is added.
static func basic_label(id: int) -> String:
	var d := CardDB.get_def(id)
	return "%s (%s)" % [d["name"], d["type"]]


## The deck's most common basic unit (the first of them in the deck on a tie), or -1 when it has none: the one an Add a
## basic unit reward copies.
static func deck_basic(deck: Array) -> int:
	var counts := {}
	var best := -1
	for id in deck:
		if CardDB.get_def(int(id))["category"] != "basic_unit":
			continue
		counts[int(id)] = int(counts.get(int(id), 0)) + 1
		if best == -1 or counts[int(id)] > counts[best]:
			best = int(id)
	return best


## Card summaries of every basic unit (the Type x Race pickers' previews).
static func basic_options() -> Array:
	var out := []
	for d in CardDB.all():
		if d["category"] == "basic_unit":
			out.append(card_summary(int(d["id"])))
	return out


## Display summary of card `id` (name, cost, stats, rules text, support status) for menus and rewards.
static func card_summary(id: int) -> Dictionary:
	var d := CardDB.get_def(id)
	return {"id": id, "name": d["name"], "category": d["category"], "cost_text": CardDB.cost_label(d),
		"atk": d["atk"], "def": d["def"], "type": d["type"], "race": d["race"],
		"text": MatchView.rules_text(d), "support": CardScripts.support_status(id)}


# ---------------------------------------------------------------- setup

## Starts the series at the deck stage. `overrides` replace settings of mode_config.json: best_of, deck_mode, deck_modes,
## seed, names, rewards_per_game, campaign_room, ... "draft" is merged into the draft settings; "draft_quota" replaces the
## picks per category (tests and development drivers: no menu offers it), and a bad one is reported in the log.
func setup(overrides: Dictionary = {}) -> void:
	CardDB.ensure_loaded()
	cfg = load_mode_config()
	var draft_over: Variant = overrides.get("draft", null)
	cfg.merge(overrides, true)
	if draft_over is Dictionary:
		# A partial "draft" override keeps the other draft settings (offer size, basic copies).
		var base: Dictionary = load_mode_config()["draft"]
		base.merge(draft_over, true)
		cfg["draft"] = base
	var quota_error := ""
	if overrides.has("draft_quota"):
		quota_error = SeriesDraft.validate_quota(overrides["draft_quota"])
		if quota_error == "":
			var q := {}
			for cat in SeriesDraft.CATEGORIES:
				q[cat] = int(overrides["draft_quota"].get(cat, 0))
			cfg["draft"]["quota"] = q
	cfg["draft"]["quota"].erase(SeriesDraft.LEGACY_BASIC_KEY)
	_normalise_deck_modes()
	_seed = int(cfg.get("seed", Time.get_ticks_usec()))
	rng.seed = _seed
	if cfg.has("names"):
		names = cfg["names"]
	starters = load_starters()
	telemetry_ids = {"series": new_telemetry_id()}
	save_id = "%d_%04d" % [int(Time.get_unix_time_from_system()), rng.randi_range(0, 9999)]
	stage = STAGE_DECKS
	for p in 2:   # in seat order: the first offers are the series' first draws, so a seed always gives the same ones
		if seat_deck_mode(p) == "draft":
			drafting.start(self, p)
	if seat_deck_mode(0) == seat_deck_mode(1):
		log_line("Series start: best of %d, %s decks." % [cfg["best_of"], cfg["deck_mode"]])
	else:
		var dp := 0 if seat_deck_mode(0) == "draft" else 1
		log_line("Series start: best of %d; %s drafts, %s brings a deck." % [cfg["best_of"], names[dp], names[1 - dp]])
	if overrides.get("campaign_room") is Dictionary:
		_setup_campaign(overrides["campaign_room"])
	if seat_deck_mode(0) == "draft" or seat_deck_mode(1) == "draft":
		if quota_error != "":
			log_line("Draft composition not used (%s) The default counts apply." % quota_error)
		log_line("Draft: %s, plus %d copies of a basic unit each player chooses." % [SeriesDraft.composition_text(cfg["draft"]["quota"]), int(cfg["draft"]["basic_copies"])])


## Per-seat deck modes (in a hosted lobby each player picks their own deck or draft): a valid `deck_modes` override
## ([seat 0, seat 1], each in DECK_MODES) is kept and `deck_mode` becomes its summary ("draft" when either seat drafts);
## anything else is dropped and both seats follow `deck_mode`.
func _normalise_deck_modes() -> void:
	# A config without a chosen mode (a lobby before the player chose) is a deck series; the menus never start one.
	if not (str(cfg.get("deck_mode", "")) in DECK_MODES):
		cfg["deck_mode"] = "starter"
	var dm: Variant = cfg.get("deck_modes", null)
	if dm == null:
		return
	if dm is Array and dm.size() == 2 and str(dm[0]) in DECK_MODES and str(dm[1]) in DECK_MODES:
		cfg["deck_modes"] = [str(dm[0]), str(dm[1])]
		cfg["deck_mode"] = "draft" if "draft" in cfg["deck_modes"] else "starter"
	else:
		cfg.erase("deck_modes")


## Seat `p`'s deck mode ("starter": a custom or Structure deck; "draft"): its own choice when the series has per-seat
## modes (a hosted lobby), else the series' `deck_mode`.
func seat_deck_mode(p: int) -> String:
	return view_deck_mode(cfg, p)


## Seat `seat`'s deck mode as series view `view` gives it ("deck_modes", else the view's "deck_mode").
static func view_deck_mode(view: Dictionary, seat: int) -> String:
	var dm: Variant = view.get("deck_modes", null)
	if dm is Array and dm.size() == 2 and seat >= 0 and seat < 2:
		return str(dm[seat])
	return String(view.get("deck_mode", "starter"))


## True in a bot series (custom decks) whose player chooses the bot's deck. The bot then waits at the deck stage;
## LocalHost locks the chosen deck in.
func bot_deck_pick() -> bool:
	return String(cfg.get("mode", "")) == "bot" and String(cfg.get("deck_mode", "")) == "starter" and bool(cfg.get("bot_deck_pick", false))


## The bot's difficulty in a bot series, as cfg "bot_level" names it ("" when it names none: a save from before
## difficulties; and for every other series). BotPlayer.level_for decides what is played.
func bot_level() -> String:
	return str(cfg.get("bot_level", "")) if String(cfg.get("mode", "")) == "bot" else ""


## Seat `p`'s table and card back, {"table", "back"} (presentation only: the board draws the opponent's table on its top
## half and their back on their cards). The seat's own choice from cfg "cosmetics" ([seat 0, seat 1]: an online player's,
## the tutorial opponent's), else for a bot seat its roll or its deck's combination (DeckCosmetics), else {} (the viewer's
## own choice).
func seat_cosmetics(p: int) -> Dictionary:
	var cosmetics_cfg: Variant = cfg.get("cosmetics", null)
	if cosmetics_cfg is Array and p >= 0 and p < (cosmetics_cfg as Array).size():
		var c := DeckCosmetics.sanitize(cosmetics_cfg[p])
		if not c.is_empty():
			return c
	# Practice against the bot: one roll for the whole series, kept in cfg (so in its save too). It comes from a generator
	# of its own, so the series' draws are untouched.
	if p == 1 and String(cfg.get("mode", "")) == "bot":
		var r := RandomNumberGenerator.new()
		r.seed = hash([_seed, "bot_cosmetics"])
		var rolled := DeckCosmetics.random(r)
		set_seat_cosmetics(1, rolled)
		return rolled
	if p == 1 and String(cfg.get("mode", "")) == "campaign":
		return DeckCosmetics.for_deck(String(deck_names[1]), decks[1])
	return {}


## Sets seat `p`'s table and card back (cfg "cosmetics", so a save keeps them); anything malformed clears it.
func set_seat_cosmetics(p: int, c: Variant) -> void:
	_set_seat_cfg("cosmetics", p, DeckCosmetics.sanitize(c))


## Seat `p`'s card looks by card id (CardCollection.deck_looks: finish / alt art per copy and the chosen border), sent with
## a custom deck and kept in cfg "looks" ([seat 0, seat 1]), so a save keeps them. {} (default cards) for every other deck.
func seat_looks(p: int) -> Dictionary:
	var lk: Variant = cfg.get("looks", null)
	if lk is Array and p >= 0 and p < (lk as Array).size() and lk[p] is Dictionary:
		return lk[p]
	return {}


## Sets seat `p`'s card looks (CardCollection.clean_looks: anything unknown falls back to default).
func set_seat_looks(p: int, looks: Variant) -> void:
	_set_seat_cfg("looks", p, CardCollection.clean_looks(looks))


## Sets seat `p`'s entry of the per-seat setting cfg[`key`] ([seat 0, seat 1], made when missing).
func _set_seat_cfg(key: String, p: int, value: Dictionary) -> void:
	if p < 0 or p > 1:
		return
	var both: Variant = cfg.get(key, null)
	if not (both is Array) or (both as Array).size() != 2:
		both = [{}, {}]
	both[p] = value
	cfg[key] = both


# ---------------------------------------------------------------- campaign rooms

## Sets up a campaign room (see `campaign`):
##   "draft"  the run's opening draft; the bot seat takes no part (ready at once) and the series ends as soon as the player
##            confirms the deck (no game);
##   "combat" the player's deck ("decks"[0], "upgrades"[0]) at its HP ("hp") against an encounter deck ("decks"[1]) at
##            "enemy_hp", one game; a win opens the rewards with the room's gold ("gold" + "earn") and the card offer
##            ("spoils"), a loss or the boss ends the series;
##   "rest"   no game: the rewards at once, with the run's gold.
func _setup_campaign(c: Dictionary) -> void:
	campaign = c.duplicate(true)
	var top := int(campaign.get("max_hp", cfg["campaign"]["max_hp"]))
	campaign.merge({"max_hp": top, "heal": int(top / 2.0)})
	campaign_hp = int(campaign.get("hp", top))
	campaign_gold = int(campaign.get("gold", 0))
	var dk: Array = campaign.get("decks", [[], []])
	var ups: Array = campaign.get("upgrades", [[], []])
	match String(campaign.get("kind", "")):
		"draft":
			deck_ready[1] = true
		"combat":
			for p in 2:
				set_deck(p, (dk[p] as Array).map(func(i): return int(i)), ups[p] if p < ups.size() else [])
				deck_ready[p] = true
			deck_names = [String(campaign.get("deck_name", "")), String(campaign.get("enemy_name", ""))]
			first_player = rng.randi_range(0, 1)
			_start_game()
			# The run's max HP is the player's maximum in the fight; the enemy's is its starting HP.
			game.players[0]["max_hp"] = top
			game.players[0]["hp"] = mini(campaign_hp, top)
			if campaign.has("enemy_hp"):
				game.players[1]["hp"] = int(campaign["enemy_hp"])
				game.players[1]["max_hp"] = int(campaign["enemy_hp"])
		"rest":
			set_deck(0, (dk[0] as Array).map(func(i): return int(i)), ups[0] if ups.size() > 0 else [])
			deck_ready = [true, true]
			stage = STAGE_REWARDS
			rewarding.open_room(campaign_gold)


## True in a campaign room (any kind).
func is_campaign() -> bool:
	return not campaign.is_empty()


## {"t": "leave_room"} (the in-game menu's Save and leave on a campaign room's rewards): the player's rewards end here as if
## Finish was pressed, with what was bought so far and the gold left; an open offer is dropped. The series is then over, so
## the campaign takes the room as done (CampaignRun.finish_series) and saves the run.
func _leave_campaign_room(p: int) -> String:
	if not is_campaign() or p != 0 or stage != STAGE_REWARDS:
		return "Only a campaign room's rewards can be left this way."
	rewarding.close(0)
	campaign_gold = int(rewards[0]["left"])
	log_line("%s leaves the rewards." % names[0])
	note("reward", {"p": 0, "t": "leave_room", "cmd": {"t": "leave_room"}, "offer": [], "deck": decks[0].duplicate(), "done": true})
	_end_series()
	return ""


func wins_needed() -> int:
	return int(int(cfg["best_of"]) / 2.0) + 1


func _end_series() -> void:
	stage = STAGE_OVER
	note("series_over", {})


# ---------------------------------------------------------------- commands

## Validates and applies a series-level or in-game command from player p. Returns "" or why it is refused.
func submit(p: int, cmd: Dictionary) -> String:
	var t: String = cmd.get("t", "")
	var err := ""
	if t == "forfeit_series":
		# Leaving mid-series: the whole series is lost and the save is marked over, so it is no longer offered.
		if stage == STAGE_OVER:
			return "The series is over."
		forfeit(p, "%s left the series" % names[p])
		checkpoint.emit()
		return ""
	if t == "leave_room":
		err = _leave_campaign_room(p)
		if err == "":
			checkpoint.emit()
			changed.emit()
		return err
	if t == "trap_prompts":
		# Kept for the whole series (every new game starts with it) and applied to the current game at once.
		var mode := String(cmd.get("mode", ""))
		if not (mode in EffectEngine.TRAP_PROMPT_MODES):
			return "Unknown Trap prompt setting."
		trap_prompts[p] = mode
		if game != null and game.winner == -1:
			err = game.submit(p, cmd)
			if err == "" and game.winner != -1 and stage == STAGE_GAME:
				_on_game_over()
		if err == "":
			changed.emit()
		return err
	match stage:
		STAGE_GAME:
			if t == "concede_series":
				err = _concede_series(p)
			else:
				err = game.submit(p, cmd)
				if err == "" and game.winner != -1:
					_on_game_over()
		STAGE_DECKS:
			err = _deck_command(p, cmd)
		STAGE_REWARDS:
			err = _reward_command(p, cmd)
		STAGE_FIRST:
			err = _first_command(p, cmd)
		_:
			err = "The series is over."
	if err == "":
		changed.emit()
	return err


## After the reconnection wait the host may claim the CURRENT GAME only; the series continues with normal win thresholds.
func award_game(p: int, reason: String) -> String:
	if stage != STAGE_GAME or game == null or game.winner != -1:
		return "There is no game in progress."
	note("award", {"p": p})
	game.end_game(p, reason)
	_on_game_over()
	changed.emit()
	return ""


## Ends the whole series because player p abandoned it (or the host stops waiting for p, who disconnected).
func forfeit(p: int, reason: String) -> void:
	if stage == STAGE_OVER:
		return
	forfeit_by = p
	note("forfeit", {"p": p})
	if game != null and game.winner == -1:
		game.end_game(1 - p, reason)
		_record_game({"forfeit": true})
	_end_series()
	log_line("%s forfeits the series (%s)." % [names[p], reason])
	changed.emit()


func _concede_series(p: int) -> String:
	game.submit(p, {"t": "concede"})
	_on_game_over()
	return ""


# ---------------------------------------------------------------- saving

## True when the series sits at a between-game checkpoint that can be saved.
func at_checkpoint() -> bool:
	return stage in [STAGE_REWARDS, STAGE_FIRST, STAGE_OVER]


## The between-game checkpoint (a game under way is not saved).
func to_save() -> Dictionary:
	return {"version": 1, "save_id": save_id, "cfg": cfg, "names": names, "stage": stage,
		"decks": decks, "deck_upgrades": deck_upgrades, "deck_names": deck_names, "scores": scores, "game_no": game_no,
		"last_loser": last_loser, "first_player": first_player, "history": history,
		"rewards": rewards, "series_log": series_log, "forfeit_by": forfeit_by, "first_chosen": first_chosen,
		"seen_cards": seen_cards.map(func(d): return _str_keys(d)),
		"rng_state": str(rng.state), "seat_ids": seat_ids.map(func(x): return str(x)), "client_token": client_token,
		"telemetry_series_id": String(telemetry_ids.get("series", "")),
		"saved_at": Time.get_datetime_string_from_system()}


## `d` with string keys (JSON object keys are strings).
static func _str_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[str(k)] = d[k]
	return out


## True when `d` (parsed JSON) looks like a to_save() checkpoint this version can restore. Saves are only ever written
## between games, so any other stage (a hand-edited "game") is refused, and so is a save of a retired mode.
static func is_valid_save(d: Variant) -> bool:
	if not (d is Dictionary):
		return false
	for k in ["save_id", "cfg", "names", "stage", "decks", "deck_names", "scores", "game_no", "last_loser",
			"first_player", "history", "rewards", "series_log", "rng_state"]:
		if not d.has(k):
			return false
	if not (d["cfg"] is Dictionary) or not d["cfg"].has("best_of"):
		return false
	if String(d["cfg"].get("mode", "")) in RETIRED_MODES:
		return false
	for k in ["names", "scores", "decks", "rewards"]:
		if not (d[k] is Array) or d[k].size() != 2:
			return false
	return d["stage"] in [STAGE_REWARDS, STAGE_FIRST, STAGE_OVER]


## Restores a series saved with to_save(). JSON numbers come back as floats.
static func from_save(d: Dictionary) -> Series:
	var s := Series.new()
	CardDB.ensure_loaded()
	s.cfg = d["cfg"]
	s.names = d["names"]
	if not s.cfg.has("mode") and String(s.names[1]) == "Bot":
		s.cfg["mode"] = "bot"   # a save from before cfg "mode", as SeriesStore.list reads it
	s.stage = d["stage"]
	s.decks = d["decks"].map(func(dk): return CardDB.sanitize_deck(dk))   # no transformation-only cards
	var ups: Variant = d.get("deck_upgrades", [[], []])                  # none before deck upgrades: every copy plain
	for p in 2:
		s.deck_upgrades[p] = ups[p] if ups is Array and ups.size() == 2 and ups[p] is Array else []
		s._normalise_upgrades(p)
	s.deck_names = d["deck_names"]
	s.scores = d["scores"].map(func(x): return int(x))
	s.game_no = int(d["game_no"])
	s.last_loser = int(d["last_loser"])
	s.first_player = int(d["first_player"])
	s.first_chosen = bool(d.get("first_chosen", false)) and s.stage == STAGE_FIRST
	s.history = d["history"]
	for h in s.history:
		h["winner"] = int(h["winner"])
		h["game"] = int(h["game"])
		h["turns"] = int(h["turns"])
		h["hp"] = h["hp"].map(func(x): return int(x))
	var sc: Variant = d.get("seen_cards", [])
	for p in 2:
		s.seen_cards[p] = {}
		if sc is Array and sc.size() == 2 and sc[p] is Dictionary:
			for k in sc[p]:
				s.seen_cards[p][int(k)] = int(sc[p][k])
	_points_to_gold(s.cfg, d["rewards"])
	s.rewarding.restore(d["rewards"])
	s.series_log = d["series_log"]
	s.forfeit_by = int(d.get("forfeit_by", -1))
	s.save_id = d["save_id"]
	s.seat_ids = d.get("seat_ids", ["0", "0"]).map(func(x): return int(x))
	s.client_token = String(d.get("client_token", ""))
	s.rng.state = int(d["rng_state"])
	s.telemetry_ids = {"series": String(d.get("telemetry_series_id", ""))}
	if s.telemetry_ids["series"] == "":
		s.telemetry_ids["series"] = new_telemetry_id()
	s.starters = load_starters()
	s.deck_ready = [true, true]
	s.log_line("Series resumed from save (%s)." % d.get("saved_at", "?"))
	return s


## Turns the settings and reward states of a save from before gold (its rewards cost points) into gold.
static func _points_to_gold(saved_cfg: Dictionary, saved_rewards: Array) -> void:
	if int(saved_cfg.get("rewards_per_game", 400)) >= GOLD_PER_POINT:
		return
	saved_cfg["rewards_per_game"] = int(saved_cfg.get("rewards_per_game", 4)) * GOLD_PER_POINT
	var rc: Variant = saved_cfg.get("reward_costs", {})
	if rc is Dictionary:
		for k in rc:
			if rc[k] is int or rc[k] is float:
				rc[k] = int(rc[k]) * GOLD_PER_POINT
	for r in saved_rewards:
		if r is Dictionary and r.has("left"):
			r["left"] = int(r["left"]) * GOLD_PER_POINT


# ---------------------------------------------------------------- decks

## Sets seat p's deck (every copy plain unless `ups` says otherwise) and lines the upgrades up with it.
func set_deck(p: int, ids: Array, ups: Array = []) -> void:
	decks[p] = ids.duplicate()
	deck_upgrades[p] = ups.duplicate(true)
	_normalise_upgrades(p)


## Appends a copy of card `id` to seat p's deck, plain unless `ups` (upgrade keys) is given.
func append_card(p: int, id: int, ups: Array = []) -> void:
	decks[p].append(id)
	deck_upgrades[p].append(CardUpgrades.normalise(id, ups.duplicate()))


## Pads or truncates deck_upgrades[p] to decks[p] and cleans every entry (CardUpgrades.normalise).
func _normalise_upgrades(p: int) -> void:
	var src: Variant = deck_upgrades[p]
	if not (src is Array):
		src = []
	var out := []
	for i in decks[p].size():
		out.append(CardUpgrades.normalise(int(decks[p][i]), src[i] if i < src.size() else []))
	deck_upgrades[p] = out


func _deck_command(p: int, cmd: Dictionary) -> String:
	if deck_ready[p]:
		return "Your deck is already locked in."
	match cmd.get("t", ""):
		"pick_starter":
			if seat_deck_mode(p) != "starter":
				return "This series uses drafting."
			var i := int(cmd.get("index", -1))
			if i < 0 or i >= starters.size():
				return "No such starter deck."
			_lock_deck(p, starters[i]["main"] + starters[i]["extra"], starters[i]["name"])
			set_seat_looks(p, {})
			note("deck_locked", {"p": p, "source": "prebuilt", "name": deck_names[p]})
			log_line("%s locks in a deck." % names[p])
		"custom_deck":
			if seat_deck_mode(p) == "draft":
				return "This series uses drafting."
			var raw_cards: Variant = cmd.get("cards", [])
			if not (raw_cards is Array) or not (cmd.get("name", "") is String):
				return "Malformed deck."
			if raw_cards.size() > MAX_CUSTOM_DECK:
				return "Decks are limited to %d cards for performance." % MAX_CUSTOM_DECK
			var ids := []
			for raw in raw_cards:
				if not (raw is int or raw is float):
					return "Malformed deck."
				var id := int(raw)
				if not CardDB.has(id):
					return "Unknown card id %d." % id
				ids.append(id)
			if ids.is_empty():
				return "A deck needs at least one card."
			var cap_err := DeckStore.validate(ids)
			if cap_err != "":
				return cap_err
			_lock_deck(p, CardDB.sanitize_deck(ids), String(cmd.get("name", "Custom deck")).substr(0, 40))
			set_seat_looks(p, cmd.get("looks", {}))
			note("deck_locked", {"p": p, "source": "custom", "name": ""})
			log_line("%s locks in a custom deck." % names[p])
		"draft_category", "draft_pick", "draft_basic", "draft_confirm", "draft_bonus":
			if seat_deck_mode(p) != "draft":
				return "This series uses custom decks, not a draft."
			var err := drafting.command(self, p, cmd)
			if err != "":
				return err
			if String(cmd["t"]) == "draft_confirm":
				_lock_deck(p, drafting.deck(p, cfg["draft"]), "Drafted deck")
				note("draft_done", {"p": p})
				log_line("%s finishes drafting." % names[p])
		_:
			return "Choose a deck first."
	if String(campaign.get("kind", "")) == "draft":
		if deck_ready[0]:
			_end_series()   # the run's deck is drafted: the campaign takes it to the map
		return ""
	if deck_ready[0] and deck_ready[1]:
		first_player = rng.randi_range(0, 1)
		log_line("Coin flip: %s goes first in game 1 (proposal P-01)." % names[first_player])
		_start_game()
	return ""


func _lock_deck(p: int, ids: Array, deck_name: String) -> void:
	set_deck(p, ids)
	deck_names[p] = deck_name
	deck_ready[p] = true


## The bonus cards a seat may add to its drafted deck.
func draft_bonus_options() -> Array:
	return SeriesDraft.bonus_options(cfg)


## True once seat p has drafted every card (its deck locks in when it confirms).
func draft_complete(p: int) -> bool:
	return drafting.complete(p)


# ---------------------------------------------------------------- games

func _start_game() -> void:
	game_no += 1
	stage = STAGE_GAME
	game = MatchEngine.new()
	game.dev_commands = DevMode.enabled() and not (String(cfg.get("mode", "")) in ["lan", "steam"])
	telemetry_ids["game"] = new_telemetry_id()
	note("game_create", {})
	for p in 2:
		_normalise_upgrades(p)   # a deck set from outside the Series still lines up
	game.setup(decks.duplicate(true), first_player, rng.randi(), {"names": names, "start_hp": int(cfg["start_hp"]),
		"hidden_response_windows": cfg.get("hidden_response_windows", false), "fatigue_damage": int(cfg.get("fatigue_damage", 2)),
		"upgrades": deck_upgrades.duplicate(true), "looks": [seat_looks(0), seat_looks(1)]})
	for p in 2:
		if trap_prompts[p] != "":
			game.players[p]["trap_prompts"] = trap_prompts[p]
	log_line("Game %d begins. %s goes first." % [game_no, names[first_player]])


## Adds the finished game to the history (with the keys of `more`) and to the cards each seat has seen.
func _record_game(more: Dictionary = {}) -> void:
	var h := {"game": game_no, "winner": game.winner, "turns": game.turn, "hp": [game.players[0]["hp"], game.players[1]["hp"]]}
	h.merge(more)
	h["mvp"] = mvp_of(game)
	history.append(h)
	remember_seen()


## Folds the current game's seen cards into seen_cards (most copies of each card seen in one game).
func remember_seen() -> void:
	if game == null:
		return
	for p in 2:
		seen_cards[p] = merged_seen(seen_cards[p], game.seen_ever[p])


## `known` (card id -> copies) with the cards of `ever` (uid -> card id) counted in: each id keeps
## the larger of its known copies and its copies in `ever`.
static func merged_seen(known: Dictionary, ever: Dictionary) -> Dictionary:
	var out := known.duplicate()
	var counts := {}
	for uid in ever:
		var id := int(ever[uid])
		counts[id] = int(counts.get(id, 0)) + 1
	for id in counts:
		out[id] = maxi(int(out.get(id, 0)), int(counts[id]))
	return out


## Each seat's most valuable card of game `m`: the card it played most often (GameCore.played), the dearer card on a tie,
## then the lower id; -1 for a seat that played nothing. Saved in the game's history entry ("mvp": [seat 0, seat 1]);
## entries of older saves have none.
static func mvp_of(m: GameCore) -> Array:
	var out := [-1, -1]
	if m == null:
		return out
	for p in 2:
		var best := -1
		var best_n := 0
		var best_cost := -1
		var plays: Dictionary = m.played[p] if p < m.played.size() else {}
		for id in plays:
			var n := int(plays[id])
			var c: Variant = CardDB.get_def(int(id)).get("cost", null) if CardDB.has(int(id)) else null
			var cost := int(c) if (c is int or c is float) else 0
			if n > best_n or (n == best_n and (cost > best_cost or (cost == best_cost and int(id) < best))):
				best = int(id)
				best_n = n
				best_cost = cost
		out[p] = best
	return out


func _on_game_over() -> void:
	var w: int = game.winner
	if w == -1:
		return
	note("game_over", {})
	scores[w] += 1
	last_loser = 1 - w
	_record_game()
	log_line("Game %d: %s wins. Score %d-%d." % [game_no, names[w], scores[0], scores[1]])
	if is_campaign():
		_campaign_game_over(w)
	elif scores[w] >= wins_needed():
		stage = STAGE_OVER
		log_line("%s wins the series %d-%d." % [names[w], scores[0], scores[1]])
		note("series_over", {})
	else:
		stage = STAGE_REWARDS
		for p in 2:
			rewarding.open(p, int(cfg["rewards_per_game"]))
	checkpoint.emit()


## A campaign fight ended: the player's HP carries on (never above max_hp); a loss or the boss ends the series, a win opens
## the rewards with the room's gold and, free, one of the beaten deck's cards ("spoils").
func _campaign_game_over(w: int) -> void:
	campaign_hp = clampi(int(game.players[0]["hp"]), 0, int(campaign["max_hp"]))
	campaign_gold += int(game.players[0].get("gold_gain", 0))   # gained by upgrades in the fight, won or lost
	if w != 0 or bool(campaign.get("boss", false)):
		_end_series()
		return
	campaign_gold += int(campaign.get("earn", 0))
	stage = STAGE_REWARDS
	rewarding.open_room(campaign_gold)
	rewards[0]["spoils"] = (campaign.get("spoils", []) as Array).map(func(i): return int(i))
	rewards[0]["spoils_taken"] = false


# ---------------------------------------------------------------- rewards and the first player

func _reward_command(p: int, cmd: Dictionary) -> String:
	var err := rewarding.command(self, p, cmd)
	if err != "":
		return err
	if rewarding.all_done():
		if is_campaign():
			_end_series()   # the room is done: back to the map
		else:
			stage = STAGE_FIRST
			first_chosen = false
			duel_ready = [false, false]
	checkpoint.emit()
	return ""


## The gold each reward costs in this series.
func reward_costs() -> Dictionary:
	return SeriesRewards.costs(cfg)


## Who-goes-first stage. "first_player" {who}: the loser of the last game chooses, and may change the choice until they are
## ready. "start_duel": the seat is ready for the next duel (the loser only after choosing). The duel starts once the choice
## is made and both seats are ready.
func _first_command(p: int, cmd: Dictionary) -> String:
	match String(cmd.get("t", "")):
		"first_player":
			if p != last_loser:
				return "The loser of the previous game chooses who goes first."
			if duel_ready[p]:
				return "You are ready; the next duel starts when your opponent is."
			var w := int(cmd.get("who", -1))
			if w != 0 and w != 1:
				return "Choose a player."
			first_player = w
			first_chosen = true
			checkpoint.emit()
		"start_duel":
			if duel_ready[p]:
				return "You are already ready for the next duel."
			if p == last_loser and not first_chosen:
				return "Choose who goes first, then start the next duel."
			duel_ready[p] = true
		_:
			return "Waiting for the first-player choice."
	if first_chosen and duel_ready[0] and duel_ready[1]:
		note("first_choice", {"p": last_loser, "who": first_player})
		log_line("%s chose %s to go first." % [names[last_loser], names[first_player]])
		_start_game()
	return ""


# ---------------------------------------------------------------- views

## What both players and spectators may know, for the viewer of seat `seat`.
func _public_view(seat: int, deck_mode: String) -> Dictionary:
	return {"you": seat, "stage": stage, "scores": scores.duplicate(), "game_no": game_no,
		"best_of": cfg["best_of"], "names": names.duplicate(), "series_log": series_log.duplicate(),
		"history": history.duplicate(true), "last_loser": last_loser, "deck_mode": deck_mode,
		"deck_modes": [seat_deck_mode(0), seat_deck_mode(1)], "deck_ready": deck_ready.duplicate()}


## The series as seat `p` sees it.
func view_for(p: int) -> Dictionary:
	var v := _public_view(p, seat_deck_mode(p))
	v.merge({"deck_name": deck_names[p], "forfeit_by": forfeit_by,
		"save_id": save_id, "at_checkpoint": at_checkpoint(), "tel_ids": telemetry_ids.duplicate(),
		"mode": String(cfg.get("mode", "")), "bot_deck_pick": bot_deck_pick(),
		"cosmetics": [seat_cosmetics(0), seat_cosmetics(1)]})
	if is_campaign() and p == 0:
		# The run's HP and gold, for the player's own seat only.
		v["campaign"] = {"kind": String(campaign.get("kind", "")), "hp": campaign_hp, "max_hp": int(campaign["max_hp"]),
			"gold": campaign_gold, "heal": int(campaign["heal"]), "room": String(campaign.get("room_kind", "")),
			"floor": int(campaign.get("floor", 0)), "floors": int(campaign.get("floors", 0)),
			"seed": String(campaign.get("seed", ""))}
	if game != null:
		v["match"] = MatchView.build(game, p)
	match stage:
		STAGE_DECKS:
			if seat_deck_mode(p) == "starter":
				v["starters"] = starters.map(func(s): return {"name": s["name"], "theme": s["theme"],
					"main": s["main"].map(func(i): return card_summary(i)), "extra": s["extra"].map(func(i): return card_summary(i))})
				if deck_ready[p] and seat_deck_mode(1 - p) == "draft":
					# A mixed lobby: the locked-in deck seat waits on the drafting seat and sees its progress (not while
					# choosing: each pick would rebuild the deck page).
					v["opponent_draft"] = drafting.progress(1 - p)
			else:
				v["draft"] = drafting.view(self, p)
		STAGE_REWARDS:
			v["rewards"] = rewarding.view(self, p)
		STAGE_FIRST:
			v["next"] = {"first_chosen": first_chosen, "first_player": first_player if first_chosen else -1,
				"you_ready": duel_ready[p], "opponent_ready": duel_ready[1 - p]}
	if stage != STAGE_GAME:
		v["deck"] = _deck_view(p)
	return v


## Seat `p`'s deck, one entry per copy: its card, its place in the deck (`deck_index`, what the reward commands take), its
## upgrades and whether Upgrade a card can take it.
func _deck_view(p: int) -> Array:
	var out := []
	for i in decks[p].size():
		var e := card_summary(int(decks[p][i]))
		e["deck_index"] = i
		e["upgrades"] = (deck_upgrades[p][i] if i < deck_upgrades[p].size() else []).duplicate()
		e["upgradable"] = not CardUpgrades.available(int(decks[p][i]), e["upgrades"], is_campaign()).is_empty()
		out.append(e)
	return out


## What a spectator of the series sees, oriented to seat `orient`. The match is the spectator redaction
## (MatchView.build_spectator; `as_seat` = the player who allowed this spectator to see their cards, or -1). Between duels
## only public progress is given: no deck lists, starter choices, offers or telemetry ids.
func spectator_view(orient: int, as_seat: int = -1) -> Dictionary:
	var v := _public_view(clampi(orient, 0, 1), String(cfg["deck_mode"]))
	v.merge({"forfeit_by": forfeit_by, "save_id": save_id,
		"at_checkpoint": at_checkpoint(), "mode": String(cfg.get("mode", "")), "spectator": true,
		"cosmetics": [seat_cosmetics(0), seat_cosmetics(1)]})
	if game != null:
		v["match"] = MatchView.build_spectator(game, orient, as_seat)
	match stage:
		STAGE_DECKS:
			if cfg["deck_mode"] != "starter":
				v["draft_progress"] = [0, 1].map(func(p): return {"step": draft[p].get("step", 0), "total": draft[p].get("total", 0)})
		STAGE_REWARDS:
			v["rewards_done"] = [bool(rewards[0].get("done", false)), bool(rewards[1].get("done", false))]
		STAGE_FIRST:
			v["next"] = {"first_chosen": first_chosen, "first_player": first_player if first_chosen else -1,
				"ready": duel_ready.duplicate()}
	return v
