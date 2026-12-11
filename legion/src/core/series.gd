class_name Series
extends RefCounted
## Authority for a whole series: deck selection or draft, games, score, between-game
## rewards for both players and the loser's first-player choice. Wraps one
## MatchEngine per game. Per-game state (HP, statuses, runes, Exhaust, cost changes)
## is discarded between games because each game builds fresh card instances; only
## the deck lists and the score carry forward.

signal changed
## Emitted at between-game checkpoints (P-02: series can be saved/resumed between games).
signal checkpoint

const STAGE_DECKS := "decks"
const MAX_CUSTOM_DECK := 500
const STAGE_GAME := "game"
const STAGE_REWARDS := "rewards"
const STAGE_FIRST := "first_player"
const STAGE_OVER := "over"
## The deck modes a seat may take: a custom (or Structure) deck, or a draft.
const DECK_MODES := ["starter", "draft"]
## Card types offered by an add-card reward (user feedback 2026-10-16: choose the type first).
## F03-11: Fusion, Arcane and Spirit form one "extra" (Extra Deck) group drawing from all three.
const REWARD_TYPES := ["unit", "spell", "trap", "power", "extra"]
## Draft categories in their display order (F03-10 / F03-11: one combined Extra Deck category).
## F06-06: the basic unit is not a drafted category; each player chooses it by Type and Race and
## gets `basic_copies` copies. Owner feedback 2026-10-18: there is no draft setup or category
## order: a player drafts the categories in any order and may change the basic unit at any time
## until the draft is done.
const DRAFT_CATEGORIES := ["unit", "spell", "trap", "power", "extra"]
## Quota key of the basic-unit category before F06-06; still accepted (and ignored) in old overrides.
const LEGACY_BASIC_KEY := "basic"
## Player-facing names of draft / reward categories.
const DRAFT_LABELS := {"unit": "Unit", "spell": "Spell", "trap": "Trap", "power": "Power", "extra": "Extra Deck"}
## Upper bound per draft category (a sanity limit for the setup steppers, not a deck rule).
const DRAFT_MAX_PER_CATEGORY := 40
const EXTRA_CATEGORIES := ["fusion", "arcane", "spirit"]
## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): the reward kinds and the
## points each costs when data/mode_config.json `reward_costs` (or an override) does not say. draft =
## Draft a card (type, then 1 of 3; was "Add a card"), add = Add a card (any offerable card), duplicate,
## upgrade, remove, basic = Change basic units, extra_basic = Add a basic unit. Owner 3 Dec 2026
## (design/owner-feedback-2026-12-03.md FB-8): add 3 -> 4, upgrade 3 -> 2.
## Owner (8 Dec 2026): reward points are gold, 100 gold per former point.
const REWARD_COST_DEFAULTS := {"draft": 100, "add": 400, "duplicate": 200, "upgrade": 200, "remove": 100, "basic": 100, "extra_basic": 100, "heal": 300}
## A series saved before gold (rewards_per_game in points) is converted on load: points x GOLD_PER_POINT.
const GOLD_PER_POINT := 100
## The reward kind (its `reward_costs` key) each spending command pays for.
const REWARD_COST_KEYS := {"reward_type": "draft", "reward_choose": "add", "reward_duplicate": "duplicate",
	"reward_upgrade": "upgrade", "reward_remove": "remove", "reward_basic": "basic", "reward_extra_basic": "extra_basic",
	"reward_heal": "heal"}
## Refusal of a reward costing more than the points left.
const NOT_ENOUGH_POINTS := "Not enough reward points."
## A campaign rest site's rewards are each taken once per visit (owner, 10 Dec 2026 b, #10: campaign "once_each").
const ALREADY_TAKEN := "Already done at this rest."
## Draft bonus cards (Fusion Configuration, Rune Stone) when mode_config `draft_bonus_cards` is absent.
const DRAFT_BONUS_DEFAULT := [82, 83]

var cfg: Dictionary = {}
var names: Array = ["Player 1", "Player 2"]
var stage: String = STAGE_DECKS
var decks: Array = [[], []]          # card ids per player: main + extra
## Rewards v2: per player, an Array parallel to `decks[p]`: deck_upgrades[p][i] is the Array of upgrade
## keys (CardUpgrades) of the copy decks[p][i]. Every deck mutation keeps the two in lockstep.
var deck_upgrades: Array = [[], []]
var deck_names: Array = ["", ""]
var scores: Array = [0, 0]
var game_no: int = 0
var game: MatchEngine
var last_loser: int = -1
var first_player: int = -1
## G05: at the who-goes-first stage, true once the loser has chosen (`first_player` then holds the
## choice), and which seats have pressed Start next duel. The duel starts when both are true.
## The choice is saved; readiness is not (a resumed series asks both seats again).
var first_chosen: bool = false
var duel_ready: Array = [false, false]
## J6 (owner feedback 2026-10-22): each seat's Trap response prompt setting for this series
## (EffectEngine.TRAP_PROMPT_*; "" until the seat's client sends it). Not saved: a client sends its
## own setting again whenever its view disagrees (a new game, a resumed series, a reconnect).
var trap_prompts: Array = ["", ""]
var rng := RandomNumberGenerator.new()
var history: Array = []              # finished game summaries
## Bot memory (owner, 8 Dec 2026): per seat, the opponent's cards it has seen in this series' games, as
## card id -> most copies seen in one game (MatchEngine.seen_ever), as a player would remember a deck.
var seen_cards: Array = [{}, {}]
## Campaign (owner, 8 Dec 2026; design/campaign-mode.md): one room of a run is one Series with cfg "campaign_room":
## {"kind": "draft" | "combat" | "rest", ...} (CampaignRun.series_config). Empty for every other series.
var campaign: Dictionary = {}
## The player's (seat 0's) HP and gold in a campaign room: HP after the fight (never above max_hp) or a heal,
## and the gold left after the rewards (the reward points of the room are the gold).
var campaign_hp: int = 0
var campaign_gold: int = 0
var deck_ready: Array = [false, false]
var draft: Array = [{}, {}]          # per-player draft state
var rewards: Array = [{}, {}]        # per-player reward state
var series_log: Array = []
var forfeit_by: int = -1             # player who abandoned the series, if any
var save_id: String = ""             # identifies this series' save file
var seat_ids: Array = [0, 0]         # optional platform ids (e.g. SteamIDs) bound to seats
var client_token: String = ""        # network seat-1 token, kept so a resumed series binds the same player
var starters: Array = []
var _seed: int = 0
## Opaque random ids for telemetry: {"series": id, "game": id of the current duel}. Saved with the
## series and sent in views so both network seats report the same duel. Never drawn from `rng`.
var telemetry_ids: Dictionary = {}
## Optional telemetry observer (TelemetryCollector); it only reads.
var observer: Object = null
## Optional local statistics observer (StatsObserver); it only reads.
var stats_observer: Object = null


## Reports a series event to the telemetry observer, if any. No effect on play.
func note(kind: String, data: Dictionary) -> void:
	if observer != null:
		observer.on_series_event(self, kind, data)
	if stats_observer != null:
		stats_observer.on_series_event(self, kind, data)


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


## The draft counts per category from data/mode_config.json. J26 (owner, 22 Oct): this is the
## fixed composition of every player-started draft (4 Unit, 2 Spell, 2 Trap, 1 Power, 3 Extra Deck);
## the menu offers no counts.
static func default_draft_quota() -> Dictionary:
	var q: Dictionary = load_mode_config()["draft"]["quota"]
	var out := {}
	for cat in DRAFT_CATEGORIES:
		out[cat] = int(q.get(cat, 0))
	return out


## Why a draft composition is unusable ("" when it is fine): every category must be a whole
## number from 0 to DRAFT_MAX_PER_CATEGORY, unknown categories are refused, and at least one
## pick must be drafted (F03-10). The pre-F06-06 "basic" count is ignored, not refused.
static func validate_draft_quota(q) -> String:
	if not (q is Dictionary):
		return "The draft composition is missing."
	for k in q:
		if String(k) == LEGACY_BASIC_KEY:
			continue
		if not (String(k) in DRAFT_CATEGORIES):
			return "Unknown draft category \"%s\"." % String(k)
	var total := 0
	for cat in DRAFT_CATEGORIES:
		var v = q.get(cat, 0)
		if not (v is int or v is float) or float(v) != floorf(float(v)):
			return "%s picks must be a whole number." % DRAFT_LABELS[cat]
		if int(v) < 0 or int(v) > DRAFT_MAX_PER_CATEGORY:
			return "%s picks must be between 0 and %d." % [DRAFT_LABELS[cat], DRAFT_MAX_PER_CATEGORY]
		total += int(v)
	if total <= 0:
		return "Choose at least one card to draft."
	return ""


## Player-facing summary of a draft composition in `order` (default: DRAFT_CATEGORIES):
## "9 Unit, 3 Spell, ..." (zeros omitted).
static func draft_composition_text(q: Dictionary, order: Array = DRAFT_CATEGORIES) -> String:
	var parts := []
	for cat in order:
		var n := int(q.get(cat, 0))
		if n > 0:
			parts.append("%d %s" % [n, DRAFT_LABELS[cat]])
	return ", ".join(parts)


## The draft categories with at least one pick, in display order.
static func draft_order_default(q: Dictionary) -> Array:
	return DRAFT_CATEGORIES.filter(func(cat): return int(q.get(cat, 0)) > 0)


## The basic unit with this Type and Race, or -1 (F06-04 / F06-06).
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


## The default basic unit of a draft setup: the first Type and the first Race (F06-06).
static func default_basic() -> int:
	var races := basic_races()
	for t in CardDB.ELEMENTS:
		for r in races:
			var id := basic_for(t, r)
			if id != -1:
				return id
	return -1


## "Basic Mage (Water)": basic-unit names do not carry their Type (F03-09), so it is added.
static func basic_label(id: int) -> String:
	var d := CardDB.get_def(id)
	return "%s (%s)" % [d["name"], d["type"]]


## overrides: best_of, deck_mode, seed, names, rewards_per_game, draft_quota ...
## `draft_quota` (F03-10) is an authority-side override for tests and development drivers only:
## since J26 no player-facing path sends it, and a series saved with an old composition keeps the
## counts it was drafted with (saves are only made after the draft).
func setup(overrides: Dictionary = {}) -> void:
	CardDB.ensure_loaded()
	cfg = load_mode_config()
	var draft_over = overrides.get("draft", null)
	cfg.merge(overrides, true)
	if draft_over is Dictionary:
		# A partial "draft" override keeps the other draft settings (offer size, basic copies).
		var base: Dictionary = load_mode_config()["draft"]
		base.merge(draft_over, true)
		cfg["draft"] = base
	var quota_error := ""
	if overrides.has("draft_quota"):
		# F03-10: the series creator's (the host's) composition is authoritative for both seats.
		quota_error = validate_draft_quota(overrides["draft_quota"])
		if quota_error == "":
			var q := {}
			for cat in DRAFT_CATEGORIES:
				q[cat] = int(overrides["draft_quota"].get(cat, 0))
			cfg["draft"]["quota"] = q
	# F06-06: no basic-unit count (a pre-F06-06 config or override may still carry one).
	cfg["draft"]["quota"].erase(LEGACY_BASIC_KEY)
	_normalise_deck_modes()
	_seed = int(cfg.get("seed", Time.get_ticks_usec()))
	rng.seed = _seed
	if cfg.has("names"):
		names = cfg["names"]
	starters = load_starters()
	telemetry_ids = {"series": new_telemetry_id()}
	save_id = "%d_%04d" % [int(Time.get_unix_time_from_system()), rng.randi_range(0, 9999)]
	stage = STAGE_DECKS
	for p in 2:
		if seat_deck_mode(p) == "draft":
			draft[p] = _new_draft()
	if seat_deck_mode(0) == seat_deck_mode(1):
		_log("Series start: best of %d, %s decks." % [cfg["best_of"], cfg["deck_mode"]])
	else:
		var dp := 0 if seat_deck_mode(0) == "draft" else 1
		_log("Series start: best of %d; %s drafts, %s brings a deck." % [cfg["best_of"], names[dp], names[1 - dp]])
	if overrides.get("campaign_room") is Dictionary:
		_setup_campaign(overrides["campaign_room"])
	if seat_deck_mode(0) == "draft" or seat_deck_mode(1) == "draft":
		if quota_error != "":
			# Explained, never silent: the menu blocks this, but a bad config from elsewhere is reported.
			_log("Draft composition not used (%s) The default counts apply." % quota_error)
		_log("Draft: %s, plus %d copies of a basic unit each player chooses." % [draft_composition_text(cfg["draft"]["quota"]), int(cfg["draft"]["basic_copies"])])


func _log(text: String) -> void:
	series_log.append(text)


## Per-seat deck modes (owner, 10 Dec 2026: in a hosted lobby each player picks their own deck or draft):
## a valid `deck_modes` override ([seat 0, seat 1], each in DECK_MODES) is kept and `deck_mode` becomes its
## summary ("draft" when either seat drafts); anything else is dropped and both seats follow `deck_mode`.
func _normalise_deck_modes() -> void:
	# A config without a chosen mode (a menu panel or lobby before the player chose; owner, 10 Dec 2026, batch b, #18:
	# nothing is preselected) is a deck series; the menus never start one like that.
	if not (str(cfg.get("deck_mode", "")) in DECK_MODES):
		cfg["deck_mode"] = "starter"
	var dm = cfg.get("deck_modes", null)
	if dm == null:
		return
	if dm is Array and dm.size() == 2 and str(dm[0]) in DECK_MODES and str(dm[1]) in DECK_MODES:
		cfg["deck_modes"] = [str(dm[0]), str(dm[1])]
		cfg["deck_mode"] = "draft" if "draft" in cfg["deck_modes"] else "starter"
	else:
		cfg.erase("deck_modes")


## Seat `p`'s deck mode ("starter": a custom or Structure deck; "draft"): its own choice when the series has
## per-seat modes (a hosted lobby), else the series' `deck_mode`.
func seat_deck_mode(p: int) -> String:
	var dm = cfg.get("deck_modes", null)
	if dm is Array and dm.size() == 2 and p >= 0 and p < 2:
		return str(dm[p])
	return String(cfg.get("deck_mode", "starter"))


## Seat `seat`'s deck mode as series view `view` gives it ("deck_modes", else the view's "deck_mode").
static func view_deck_mode(view: Dictionary, seat: int) -> String:
	var dm = view.get("deck_modes", null)
	if dm is Array and dm.size() == 2 and seat >= 0 and seat < 2:
		return str(dm[seat])
	return String(view.get("deck_mode", "starter"))


# ---------------------------------------------------------------- campaign rooms

## Sets up a campaign room (see `campaign`):
##   "draft"  the run's opening draft; the bot seat takes no part (ready at once) and the series ends as soon as
##            the player confirms the deck (no game);
##   "combat" the player's deck ("decks"[0], "upgrades"[0]) at its HP ("hp") against an encounter deck ("decks"[1]),
##            one game; a win opens the rewards with the room's gold ("gold" + "earn") and the card offer
##            ("spoils"), a loss or the boss ends the series;
##   "rest"   no game: the rewards at once, with the run's gold.
func _setup_campaign(c: Dictionary) -> void:
	campaign = c.duplicate(true)
	campaign_hp = int(c.get("hp", int(c.get("max_hp", cfg.get("start_hp", 60)))))
	campaign_gold = int(c.get("gold", 0))
	match String(c.get("kind", "")):
		"draft":
			deck_ready[1] = true
		"combat":
			var dk: Array = c.get("decks", [[], []])
			var ups: Array = c.get("upgrades", [[], []])
			for p in 2:
				_set_deck(p, (dk[p] as Array).map(func(i): return int(i)), ups[p] if p < ups.size() else [])
				deck_ready[p] = true
			deck_names = [String(c.get("deck_name", "")), String(c.get("enemy_name", ""))]
			first_player = rng.randi_range(0, 1)
			_start_game()
			# Owner, 10 Dec 2026 (b) #12: the run's max HP is the player's maximum in the fight (a Heal never goes past
			# it); the enemy's is its starting HP.
			game.players[0]["max_hp"] = int(c.get("max_hp", cfg.get("start_hp", 60)))
			game.players[0]["hp"] = mini(campaign_hp, int(game.players[0]["max_hp"]))
			if c.has("enemy_hp"):
				game.players[1]["hp"] = int(c["enemy_hp"])   # elites 80, bosses 120 (owner, 9 Dec 2026, batch 4)
				game.players[1]["max_hp"] = int(c["enemy_hp"])
		"rest":
			var dk2: Array = c.get("decks", [[], []])
			var ups2: Array = c.get("upgrades", [[], []])
			_set_deck(0, (dk2[0] as Array).map(func(i): return int(i)), ups2[0] if ups2.size() > 0 else [])
			deck_ready = [true, true]
			stage = STAGE_REWARDS
			rewards[0] = _new_rewards(campaign_gold)
			rewards[1] = _new_rewards(0)
			rewards[1]["done"] = true


## True in a campaign room (any kind).
func is_campaign() -> bool:
	return not campaign.is_empty()


## {"t": "leave_room"} (owner, 9 Dec 2026: the in-game menu's Save and leave on a campaign room's rewards, after a
## won fight or at a rest): the player's rewards end here as if Finish was pressed, with what was bought so far and
## the gold left. An offer rolled but not picked is dropped (its gold was spent when it was rolled, as always). The
## series is then over, so the campaign takes the room as done (CampaignRun.finish_series) and saves the run.
func _leave_campaign_room(p: int) -> String:
	if not is_campaign() or p != 0 or stage != STAGE_REWARDS:
		return "Only a campaign room's rewards can be left this way."
	var r: Dictionary = rewards[0]
	r["offer"] = []
	r["upgrade_offer"] = []
	r["upgrade_index"] = -1
	r["pending_kind"] = ""
	r["offer_type"] = ""
	r["pending"] = false
	r["done"] = true
	campaign_gold = int(r["left"])
	_log("%s leaves the rewards." % names[0])
	note("reward", {"p": 0, "t": "leave_room", "cmd": {"t": "leave_room"}, "offer": [], "deck": decks[0].duplicate(), "done": true})
	stage = STAGE_OVER
	note("series_over", {})
	return ""


## A fresh reward state with `points` to spend.
func _new_rewards(points: int) -> Dictionary:
	# `pending`: an offer was rolled (its cost already spent) and one of it must be taken. Rewards v2:
	# `pending_kind` says which: "draft" (Draft a card: one of `offer`) or "upgrade" (Upgrade a card:
	# one of `upgrade_offer` for the copy at `upgrade_index`).
	return {"left": points, "offer": [], "done": false, "taken": [], "pending": false, "offer_type": "",
		"pending_kind": "", "upgrade_offer": [], "upgrade_index": -1}


## The campaign rewards a reward command belongs to ("" for the commands every room allows: picking from an
## offer, finishing).
static func campaign_reward_of(t: String) -> String:
	if t in ["reward_add", "reward_upgrade_pick", "reward_finish"]:
		return ""
	if t == "reward_type":
		return "draft"
	if t == "reward_claim":
		return "claim"
	return String(REWARD_COST_KEYS.get(t, t))


func wins_needed() -> int:
	return int(cfg["best_of"]) / 2 + 1


# ---------------------------------------------------------------- commands

## Validates and applies a series-level or in-game command from player p.
func submit(p: int, cmd: Dictionary) -> String:
	var t: String = cmd.get("t", "")
	var err := ""
	if t == "forfeit_series":
		# Leaving mid-series (in-game menu: Return to menu / Quit): the whole series is lost and
		# the save is marked over so it is no longer offered under Resume.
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
		# J6: a seat's Trap response prompt setting, kept for the whole series (every new game
		# starts with it) and applied to the current game at once.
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


## P-02/P-06 (user): after the reconnection wait the host may claim the CURRENT GAME
## only; the series continues with normal win thresholds.
func award_game(p: int, reason: String) -> String:
	if stage != STAGE_GAME or game == null or game.winner != -1:
		return "There is no game in progress."
	note("award", {"p": p})
	game.end_game(p, reason)
	_on_game_over()
	changed.emit()
	return ""


## Serializable between-game checkpoint (not mid-game state, per the user's answer).
func to_save() -> Dictionary:
	return {"version": 1, "save_id": save_id, "cfg": cfg, "names": names, "stage": stage,
		"decks": decks, "deck_upgrades": deck_upgrades, "deck_names": deck_names, "scores": scores, "game_no": game_no,
		"last_loser": last_loser, "first_player": first_player, "history": history,
		"rewards": rewards, "series_log": series_log, "forfeit_by": forfeit_by, "first_chosen": first_chosen,
		"seen_cards": seen_cards.map(func(d): return _str_keys(d)),
		"rng_state": str(rng.state), "seat_ids": seat_ids.map(func(x): return str(x)), "client_token": client_token,
		"telemetry_series_id": String(telemetry_ids.get("series", "")),
		"saved_at": Time.get_datetime_string_from_system()}


## J24: true in a bot series (custom decks) whose player chooses the bot's deck. The bot then waits
## at the deck stage instead of taking a random Structure deck; LocalHost locks the chosen deck in.
func bot_deck_pick() -> bool:
	return String(cfg.get("mode", "")) == "bot" and String(cfg.get("deck_mode", "")) == "starter" and bool(cfg.get("bot_deck_pick", false))


## Owner, 10 Dec 2026 b (#33): seat `p`'s table and card back, {"table", "back"} (presentation only; the board draws
## the opponent's table on its top half and their back on their cards). The seat's own choice from cfg "cosmetics"
## ([seat 0, seat 1]: an online player's, sent in their hello; the tutorial opponent's), else for the bot seat of a
## bot or campaign series its deck's combination (DeckCosmetics), else {} (the viewer's own choice).
func seat_cosmetics(p: int) -> Dictionary:
	var cos = cfg.get("cosmetics", null)
	if cos is Array and p >= 0 and p < (cos as Array).size():
		var c := DeckCosmetics.sanitize(cos[p])
		if not c.is_empty():
			return c
	# Owner, 11 Dec 2026: "when you start a series against a bot, it should randomly pick field/card customisations then
	# use that for the whole series": a bot practice series rolls its bot's table and back once (from its own seed, so
	# the series' draws are untouched) and keeps them in cfg "cosmetics" (a saved series keeps them too).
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
func set_seat_cosmetics(p: int, c) -> void:
	if p < 0 or p > 1:
		return
	var cos = cfg.get("cosmetics", null)
	if not (cos is Array) or (cos as Array).size() != 2:
		cos = [{}, {}]
	cos[p] = DeckCosmetics.sanitize(c)
	cfg["cosmetics"] = cos


## Card collection (10 Dec 2026, design/card-collection.md): seat `p`'s card looks by card id (CardCollection.deck_looks
## shape: finish / alt art per copy and the chosen border), sent with a custom deck ("custom_deck" "looks") and kept in
## cfg "looks" ([seat 0, seat 1]) so a saved series keeps them. {} (default cards) for Structure, draft, campaign and
## bot decks.
func seat_looks(p: int) -> Dictionary:
	var lk = cfg.get("looks", null)
	if lk is Array and p >= 0 and p < (lk as Array).size() and lk[p] is Dictionary:
		return lk[p]
	return {}


## Sets seat `p`'s card looks (validated with CardCollection.clean_looks: anything unknown falls back to default).
func set_seat_looks(p: int, looks: Variant) -> void:
	if p < 0 or p > 1:
		return
	var lk = cfg.get("looks", null)
	if not (lk is Array) or (lk as Array).size() != 2:
		lk = [{}, {}]
	lk[p] = CardCollection.clean_looks(looks)
	cfg["looks"] = lk


## `d` with string keys (JSON object keys are strings).
static func _str_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[str(k)] = d[k]
	return out


## True when the series sits at a between-game checkpoint that can be saved.
func at_checkpoint() -> bool:
	return stage in [STAGE_REWARDS, STAGE_FIRST, STAGE_OVER]


## Series modes older builds saved that this build can no longer play: "local" is hot-seat (two people at one screen),
## removed on 10 Dec 2026. Such a save is not valid (is_valid_save), and SeriesStore.list() deletes its file.
const RETIRED_MODES := ["local"]


## True when `d` (parsed JSON) looks like a to_save() checkpoint this version can restore. Saves
## are only ever written between games, so any other stage (e.g. a hand-edited "game") is refused, and
## so is a save of a retired mode (RETIRED_MODES).
static func is_valid_save(d) -> bool:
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
	if not (d["names"] is Array) or d["names"].size() != 2 or not (d["scores"] is Array) or d["scores"].size() != 2:
		return false
	if not (d["decks"] is Array) or d["decks"].size() != 2 or not (d["rewards"] is Array) or d["rewards"].size() != 2:
		return false
	return d["stage"] in [STAGE_REWARDS, STAGE_FIRST, STAGE_OVER]


## Restores a series saved with to_save(). JSON numbers come back as floats.
static func from_save(d: Dictionary) -> Series:
	var s := Series.new()
	CardDB.ensure_loaded()
	s.cfg = d["cfg"]
	s.names = d["names"]
	if not s.cfg.has("mode") and String(s.names[1]) == "Bot":
		# Saves from before cfg.mode: the same fallback as SeriesStore.list (a "Bot" seat name means vs bot).
		s.cfg["mode"] = "bot"
	s.stage = d["stage"]
	s.decks = d["decks"].map(func(dk): return CardDB.sanitize_deck(dk))   # L23: no transformation-only cards
	# Rewards v2: a save from before deck upgrades has none (every copy plain).
	var ups = d.get("deck_upgrades", [[], []])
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
	var sc = d.get("seen_cards", [])
	for p in 2:
		s.seen_cards[p] = {}
		if sc is Array and sc.size() == 2 and sc[p] is Dictionary:
			for k in sc[p]:
				s.seen_cards[p][int(k)] = int(sc[p][k])
	s.rewards = d["rewards"]
	if int(s.cfg.get("rewards_per_game", 400)) < GOLD_PER_POINT:
		# Saved before gold (owner, 8 Dec 2026): its points become gold.
		s.cfg["rewards_per_game"] = int(s.cfg.get("rewards_per_game", 4)) * GOLD_PER_POINT
		var rc = s.cfg.get("reward_costs", {})
		if rc is Dictionary:
			for k in rc:
				if rc[k] is int or rc[k] is float:
					rc[k] = int(rc[k]) * GOLD_PER_POINT
		for r in s.rewards:
			if r is Dictionary and r.has("left"):
				r["left"] = int(r["left"]) * GOLD_PER_POINT
	for r in s.rewards:
		if not r.is_empty():
			r["left"] = int(r["left"])
			r["offer"] = r["offer"].map(func(i): return int(i))
			r["pending"] = bool(r.get("pending", false))
			# Rewards v2: a pre-v2 pending offer is always a Draft a card offer.
			r["pending_kind"] = String(r.get("pending_kind", "draft" if r["pending"] else ""))
			r["upgrade_offer"] = r.get("upgrade_offer", []).map(func(k): return String(k))
			r["upgrade_index"] = int(r.get("upgrade_index", -1))
			r["pending"] = r["pending_kind"] != ""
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
	s._log("Series resumed from save (%s)." % d.get("saved_at", "?"))
	return s


## Ends the whole series because player p abandoned it (P-02: the host may stop
## waiting for a disconnected player, who then forfeits).
func forfeit(p: int, reason: String) -> void:
	if stage == STAGE_OVER:
		return
	forfeit_by = p
	note("forfeit", {"p": p})
	if game != null and game.winner == -1:
		game.end_game(1 - p, reason)
		history.append({"game": game_no, "winner": 1 - p, "turns": game.turn, "hp": [game.players[0]["hp"], game.players[1]["hp"]], "forfeit": true,
			"mvp": mvp_of(game)})
		remember_seen()
	stage = STAGE_OVER
	note("series_over", {})
	_log("%s forfeits the series (%s)." % [names[p], reason])
	changed.emit()


func _concede_series(p: int) -> String:
	game.submit(p, {"t": "concede"})
	_on_game_over()
	return ""


# ---------------------------------------------------------------- deck selection / draft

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
			_set_deck(p, starters[i]["main"] + starters[i]["extra"])
			set_seat_looks(p, {})            # card collection: a Structure deck shows default cards
			deck_names[p] = starters[i]["name"]
			deck_ready[p] = true
			note("deck_locked", {"p": p, "source": "prebuilt", "name": deck_names[p]})
			_log("%s locks in a deck." % names[p])
		"custom_deck":
			if seat_deck_mode(p) == "draft":
				return "This series uses drafting."
			var raw_cards = cmd.get("cards", [])
			if not (raw_cards is Array) or not (cmd.get("name", "") is String):
				return "Malformed deck."
			# Resource guard before parsing; the real size caps are DeckStore.validate below.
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
			var cap_err := DeckStore.validate(ids)   # F16: Main + Extra <= 99, Extra <= 15
			if cap_err != "":
				return cap_err
			_set_deck(p, CardDB.sanitize_deck(ids))   # L23: base cards only; Main/Extra placement follows category at game start
			set_seat_looks(p, cmd.get("looks", {}))   # card collection: the owner's copy cosmetics, validated
			deck_names[p] = String(cmd.get("name", "Custom deck")).substr(0, 40)
			deck_ready[p] = true
			note("deck_locked", {"p": p, "source": "custom", "name": ""})
			_log("%s locks in a custom deck." % names[p])
		"draft_category", "draft_pick", "draft_basic", "draft_confirm", "draft_bonus":
			if seat_deck_mode(p) != "draft":
				return "This series uses custom decks, not a draft."
			var e := _draft_command(p, cmd)
			if e != "":
				return e
		_:
			return "Choose a deck first."
	if String(campaign.get("kind", "")) == "draft":
		if deck_ready[0]:
			stage = STAGE_OVER          # the run's deck is drafted: the campaign takes it to the map
			note("series_over", {})
		return ""
	if deck_ready[0] and deck_ready[1]:
		first_player = rng.randi_range(0, 1)
		_log("Coin flip: %s goes first in game 1 (proposal P-01)." % names[first_player])
		_start_game()
	return ""


## A new seat draft: every category's picks left, the first category open, the default basic unit.
## `offers` keeps each category's current offer until a card is picked from it, so switching
## category never re-rolls an offer.
func _new_draft() -> Dictionary:
	var quota: Dictionary = cfg["draft"]["quota"]
	var cats := draft_order_default(quota)
	var left := {}
	var total := 0
	for cat in cats:
		left[cat] = int(quota[cat])
		total += int(quota[cat])
	# Owner (8 Dec 2026): the basic unit starts unchosen; the deck cannot be confirmed until one is chosen.
	return {"setup_done": true, "basic": -1, "left": left, "current": cats[0] if not cats.is_empty() else "",
		"offers": {}, "offer": [], "picked": [], "step": 0, "total": total, "drafted_order": [], "bonus": -1}


## Draft commands of seat p:
##   {"t": "draft_category", "category": c}  open category c (any with picks left)
##   {"t": "draft_pick", "index": i}         take card i of the open category's offer
##   {"t": "draft_basic", "basic_type": T, "basic_race": R}  change the basic unit (any time)
##   {"t": "draft_confirm"}                  J30: lock the drafted deck in (every card drafted)
##   {"t": "draft_bonus", "card_id": id | -1} rewards v2 (owner, 24 Nov 2026): once every card is drafted
##                                           and before confirming, add one draft bonus card
##                                           (draft_bonus_options) to the Main Deck, or -1 to take it back
## J30 (owner, 22 Oct): the last pick only completes the draft; the deck locks in on
## draft_confirm, so the basic unit can still be changed after every card is drafted.
func _draft_command(p: int, cmd: Dictionary) -> String:
	var st: Dictionary = draft[p]
	match String(cmd["t"]):
		"draft_category":
			var cat := String(cmd.get("category", ""))
			if int(st["left"].get(cat, 0)) <= 0:
				return "No picks left in that category."
			st["current"] = cat
			_ensure_offer(p)
		"draft_basic":
			if int(cfg["draft"]["basic_copies"]) <= 0:
				return "This draft gives no basic units."
			var basic := basic_for(String(cmd.get("basic_type", "")), String(cmd.get("basic_race", "")))
			if basic == -1:
				return "Choose a Type and a Race for your basic unit."
			st["basic"] = basic
		"draft_pick":
			if draft_complete(p):
				return "Every card is drafted. Confirm your selections."
			return _draft_pick(p, int(cmd.get("index", -1)))
		"draft_confirm":
			if not draft_complete(p):
				return "Draft every card first (%d of %d drafted)." % [int(st["step"]), int(st["total"])]
			if int(cfg["draft"]["basic_copies"]) > 0 and int(st["basic"]) == -1:
				return "Choose your basic unit first."
			_finish_draft(p)
		"draft_bonus":
			if not draft_complete(p):
				return "Draft every card first (%d of %d drafted)." % [int(st["step"]), int(st["total"])]
			var bid := int(cmd.get("card_id", -1))
			if bid != -1 and not (bid in draft_bonus_options()):
				return "That card is not a draft bonus card."
			# The bonus copy is kept apart from the drafted picks, so -1 never removes a drafted copy.
			st["bonus"] = bid
	return ""


## Rewards v2: the draft bonus cards a seat may add (mode_config `draft_bonus_cards`, offerable ones only).
func draft_bonus_options() -> Array:
	var raw = cfg.get("draft_bonus_cards", DRAFT_BONUS_DEFAULT)
	var out := []
	if raw is Array:
		for x in raw:
			if (x is int or x is float) and is_offerable(int(x)) and not (int(x) in out):
				out.append(int(x))
	return out


## J30: true once seat p has drafted every card (its deck locks in on draft_confirm).
func draft_complete(p: int) -> bool:
	var st: Dictionary = draft[p]
	return not st.is_empty() and int(st.get("step", 0)) >= int(st.get("total", 0))


func _finish_draft(p: int) -> void:
	var st: Dictionary = draft[p]
	var basics := []
	for i in int(cfg["draft"]["basic_copies"]):
		basics.append(st["basic"])
	var cards: Array = basics + st["picked"]
	if int(st.get("bonus", -1)) != -1:
		cards.append(int(st["bonus"]))    # rewards v2: the draft bonus card joins the Main Deck as it locks
	_set_deck(p, cards)
	deck_names[p] = "Drafted deck"
	deck_ready[p] = true
	note("draft_done", {"p": p})
	_log("%s finishes drafting." % names[p])


## Implemented cards of draft category `cat` that may be offered (Series.is_offerable).
func _draft_pool(cat: String) -> Array:
	var out := []
	for d in CardDB.all():
		if not is_offerable(int(d["id"])):
			continue
		var c: String = d["category"]
		var ok := false
		match cat:
			"unit": ok = c == "unit"
			"spell", "trap", "power": ok = c == cat
			"extra": ok = c in EXTRA_CATEGORIES
		if ok:
			out.append(d["id"])
	return out


## L3: the one place that decides whether card `id` may be offered in a draft or as a reward: it is
## implemented and collectible (L23: transformation-only cards such as Symbiote Larva are not) and not
## disabled (CardDB.DISABLED, 2026-11-10).
static func is_offerable(id: int) -> bool:
	return CardScripts.is_implemented(id) and CardDB.is_collectible(id) and not CardDB.is_disabled(id)


## L3 (owner, 5 Nov): an Extra Deck offer is always one Fusion, one Arcane and one Spirit, shown in
## that order (EXTRA_CATEGORIES), each drawn at random from its own kind. Fallback, so an offer is
## never short while cards remain: a kind with nothing to offer gives its slot to the other kinds
## (drawn from the Extra Deck cards of the other kinds not already offered), and an offer of more
## than three (a larger `offer` setting) fills its extra slots the same way. The offer stays sorted
## Fusion, Arcane, Spirit whatever filled it; with fewer cards than slots it is simply shorter.
func _extra_offer(n: int, pools: Dictionary) -> Array:
	var chosen := {}
	for k in EXTRA_CATEGORIES:
		chosen[k] = []
	var count := 0
	for k in EXTRA_CATEGORIES:
		var pool: Array = pools.get(k, [])
		if count >= n or pool.is_empty():
			continue
		var j := rng.randi_range(0, pool.size() - 1)
		chosen[k].append(pool[j])
		pool.remove_at(j)
		count += 1
	var rest := []   # [kind, id] of every card still unoffered, in kind order
	for k in EXTRA_CATEGORIES:
		for id in pools.get(k, []):
			rest.append([k, id])
	while count < n and not rest.is_empty():
		var j := rng.randi_range(0, rest.size() - 1)
		chosen[rest[j][0]].append(rest[j][1])
		rest.remove_at(j)
		count += 1
	var out := []
	for k in EXTRA_CATEGORIES:
		out.append_array(chosen[k])
	return out


## L3: the offerable Extra Deck cards by kind: {"fusion": [ids], "arcane": [...], "spirit": [...]}.
static func extra_pools() -> Dictionary:
	var out := {}
	for k in EXTRA_CATEGORIES:
		out[k] = []
	for d in CardDB.all():
		if String(d["category"]) in EXTRA_CATEGORIES and is_offerable(int(d["id"])):
			out[String(d["category"])].append(int(d["id"]))
	return out


## `n` different cards drawn at random from `pool` (fewer when it is smaller). Consumes `pool`.
func _draw_offer(pool: Array, n: int) -> Array:
	var offer := []
	for i in mini(n, pool.size()):
		var j := rng.randi_range(0, pool.size() - 1)
		offer.append(pool[j])
		pool.remove_at(j)
	return offer


func _ensure_offer(p: int) -> void:
	var st: Dictionary = draft[p]
	var cat: String = st["current"]
	if cat == "" or int(st["left"].get(cat, 0)) <= 0:
		st["offer"] = []
		return
	if not st["offers"].has(cat):
		var n := int(cfg["draft"]["offer"])
		st["offers"][cat] = _extra_offer(n, extra_pools()) if cat == "extra" else _draw_offer(_draft_pool(cat), n)
	st["offer"] = st["offers"][cat]


func _draft_pick(p: int, index: int) -> String:
	var st: Dictionary = draft[p]
	_ensure_offer(p)
	if index < 0 or index >= st["offer"].size():
		return "Invalid draft choice."
	var cat: String = st["current"]
	var id: int = st["offer"][index]
	note("draft_pick", {"p": p, "offer": st["offer"].duplicate(), "picked": id, "category": cat, "step": st["step"]})
	st["picked"].append(id)
	if not (cat in st["drafted_order"]):
		st["drafted_order"].append(cat)
	st["step"] += 1
	st["left"][cat] = int(st["left"][cat]) - 1
	st["offers"].erase(cat)
	if int(st["left"][cat]) <= 0:
		# The category is done: open the next one (in display order) with picks left.
		st["current"] = ""
		for c in DRAFT_CATEGORIES:
			if int(st["left"].get(c, 0)) > 0:
				st["current"] = c
				break
	if st["step"] >= st["total"]:
		# J30: complete, not locked in: the seat confirms (and may still change its basic unit).
		st["current"] = ""
		st["offer"] = []
		_log("%s has drafted every card." % names[p])
	else:
		_ensure_offer(p)
	return ""


# ---------------------------------------------------------------- games

func _start_game() -> void:
	game_no += 1
	stage = STAGE_GAME
	game = MatchEngine.new()
	game.dev_commands = DevMode.enabled() and not (String(cfg.get("mode", "")) in ["lan", "steam"])   # b #5: not online
	telemetry_ids["game"] = new_telemetry_id()
	note("game_create", {})
	for p in 2:
		_normalise_upgrades(p)            # defensive: a deck set from outside the Series still lines up
	game.setup(decks.duplicate(true), first_player, rng.randi(), {"names": names, "start_hp": int(cfg["start_hp"]), "hidden_response_windows": cfg.get("hidden_response_windows", false), "fatigue_damage": int(cfg.get("fatigue_damage", 2)),
		"upgrades": deck_upgrades.duplicate(true),   # rewards v2: parallel to the decks
		"looks": [seat_looks(0), seat_looks(1)]})    # card collection: each seat's card cosmetics
	for p in 2:
		if trap_prompts[p] != "":
			game.players[p]["trap_prompts"] = trap_prompts[p]   # J6: the seat's setting carries over
	_log("Game %d begins. %s goes first." % [game_no, names[first_player]])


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


## Each seat's most valuable card of game `m` (owner, 10 Dec 2026 b, #13, the game history's MVP): the card it played
## most often (GameCore.played), the dearer card on a tie, then the lower id; -1 for a seat that played nothing. Saved
## in the game's history entry ("mvp": [seat 0, seat 1]); entries from before it have none.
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
			var c = CardDB.get_def(int(id)).get("cost", null) if CardDB.has(int(id)) else null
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
	history.append({"game": game_no, "winner": w, "turns": game.turn, "hp": [game.players[0]["hp"], game.players[1]["hp"]],
		"mvp": mvp_of(game)})
	remember_seen()
	_log("Game %d: %s wins. Score %d-%d." % [game_no, names[w], scores[0], scores[1]])
	if is_campaign():
		_campaign_game_over(w)
		return
	if scores[w] >= wins_needed():
		stage = STAGE_OVER
		_log("%s wins the series %d-%d." % [names[w], scores[0], scores[1]])
		note("series_over", {})
		checkpoint.emit()
		return
	stage = STAGE_REWARDS
	for p in 2:
		# `pending`: an offer was rolled (its cost already spent) and one of it must be taken. Rewards v2:
		# `pending_kind` says which: "draft" (Draft a card: one of `offer`) or "upgrade" (Upgrade a card:
		# one of `upgrade_offer` for the copy at `upgrade_index`).
		rewards[p] = {"left": int(cfg["rewards_per_game"]), "offer": [], "done": false, "taken": [], "pending": false, "offer_type": "",
			"pending_kind": "", "upgrade_offer": [], "upgrade_index": -1}
	checkpoint.emit()


## A campaign fight ended: the player's HP carries on (never above max_hp); a loss or the boss ends the
## series, a win opens the rewards with the room's gold and its card offer (one of the beaten deck's cards).
func _campaign_game_over(w: int) -> void:
	campaign_hp = clampi(int(game.players[0]["hp"]), 0, int(campaign.get("max_hp", 60)))
	# Gold Stash (owner's CSV, 11 Dec 2026): the Gold the player's upgrades gained in the fight, won or lost.
	campaign_gold += int(game.players[0].get("gold_gain", 0))
	if w != 0 or bool(campaign.get("boss", false)):
		stage = STAGE_OVER
		note("series_over", {})
		checkpoint.emit()
		return
	campaign_gold += int(campaign.get("earn", 0))
	stage = STAGE_REWARDS
	rewards[0] = _new_rewards(campaign_gold)
	# Claim reward (owner, 9 Dec 2026, batch 4): the beaten deck's cards (its main card in the middle) are a free
	# reward of their own, listed first; the paid Draft a card and Remove a card sit beside it.
	rewards[0]["spoils"] = (campaign.get("spoils", []) as Array).map(func(i): return int(i))
	rewards[0]["spoils_taken"] = false
	rewards[1] = _new_rewards(0)
	rewards[1]["done"] = true
	checkpoint.emit()


## Implemented, non-basic cards of one reward type. "extra" (F03-11) is every Fusion, Arcane
## and Spirit card; the single categories still work for series saved before the change.
static func reward_pool(cat: String) -> Array:
	# "all" (campaign Draft a card, owner 9 Dec 2026, batch 4): the whole pool, every category.
	var cats: Array = EXTRA_CATEGORIES if cat == "extra" else (["unit", "spell", "trap", "power"] + EXTRA_CATEGORIES if cat == "all" else [cat])
	var pool := []
	for d in CardDB.all():
		if is_offerable(int(d["id"])) and d["category"] in cats:
			pool.append(d["id"])
	return pool


## The Draft a card types offered here: by category (REWARD_TYPES), a campaign room too (owner, 10 Dec 2026: "for draft
## a card we should not have just 'all cards' as the option, we should show the different categories pennants like
## regular series rewards"; it drafted from the whole pool, "all", since 9 Dec 2026, batch 4; reward_pool still reads
## "all").
func reward_types() -> Array:
	return REWARD_TYPES


## Draws the add-card offer for player p from the chosen type. L3: an Extra Deck offer is one
## Fusion, one Arcane and one Spirit, like the draft's (_extra_offer).
func _new_add_offer(p: int, cat: String) -> void:
	var n := int(cfg["reward_add_offer_count"])
	rewards[p]["offer"] = _extra_offer(n, extra_pools()) if cat == "extra" else _draw_offer(reward_pool(cat), n)


## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md). Each reward costs
## reward_costs()[kind] points, refused (NOT_ENOUGH_POINTS) when it costs more than the points left:
##   {"t": "reward_type", "category"} + {"t": "reward_add", "index"}  Draft a card (spent on the type)
##   {"t": "reward_choose", "card_id"}       Add a card from choose_pool()
##   {"t": "reward_duplicate", "deck_index"} one more copy of that deck card, with its upgrades (O29)
##   {"t": "reward_upgrade", "deck_index"} + {"t": "reward_upgrade_pick", "index"}  Upgrade a card
##   {"t": "reward_remove", "deck_index"} (or the older "card_id")
##   {"t": "reward_basic", ...}, {"t": "reward_extra_basic"}, {"t": "reward_finish"}
## While an offer is pending only its pick command is accepted.
func _reward_command(p: int, cmd: Dictionary) -> String:
	var r: Dictionary = rewards[p]
	if r["done"]:
		return "You have finished choosing rewards."
	var t: String = cmd.get("t", "")
	var kind := String(r.get("pending_kind", "draft" if r.get("pending", false) else ""))
	if kind == "draft" and t != "reward_add":
		return "Pick one of the offered cards first."
	if kind == "upgrade" and t != "reward_upgrade_pick":
		return "Pick one of the offered upgrades first."
	if is_campaign():
		var key := campaign_reward_of(t)
		if key != "" and not (key in campaign.get("rewards", [])):
			return "That reward is not offered here."
		# A rest site (owner, 10 Dec 2026 b, #10): Heal, Duplicate and Upgrade once each per visit.
		if key != "" and bool(campaign.get("once_each", false)) and key in r.get("used", []):
			return ALREADY_TAKEN
	var cost := 0
	if REWARD_COST_KEYS.has(t):
		cost = int(reward_costs()[REWARD_COST_KEYS[t]])
		if cost > int(r["left"]):
			return NOT_ENOUGH_POINTS
	var noted := cmd.duplicate(true)
	match t:
		"reward_type":
			# Draft a card: choosing the type spends the reward at once; one of the offered cards must be taken.
			var cat: String = String(cmd.get("category", ""))
			if not (cat in reward_types()) or reward_pool(cat).is_empty():
				return "Choose a card type."
			_new_add_offer(p, cat)
			r["pending_kind"] = "draft"
			r["offer_type"] = cat
		"reward_claim":
			# Claim reward: one of the beaten deck's cards, free, once.
			var sp: Array = r.get("spoils", [])
			if sp.is_empty() or bool(r.get("spoils_taken", false)):
				return "There is no reward to claim."
			var ci := int(cmd.get("index", -1))
			if ci < 0 or ci >= sp.size():
				return "Invalid card choice."
			_append_card(p, int(sp[ci]))
			r["taken"].append("Claimed %s" % CardDB.get_def(int(sp[ci]))["name"])
			r["spoils_taken"] = true
		"reward_add":
			if kind != "draft":
				return "Choose a card type first."
			var i := int(cmd.get("index", -1))
			if i < 0 or i >= r["offer"].size():
				return "Invalid card choice."
			var id: int = r["offer"][i]
			_append_card(p, id)
			r["taken"].append("Drafted %s" % CardDB.get_def(id)["name"])
			r["offer"] = []
			r["pending_kind"] = ""
			r["offer_type"] = ""
		"reward_choose":
			var cid := int(cmd.get("card_id", -1))
			if not (cid in choose_pool()):
				return "That card cannot be added."
			_append_card(p, cid)
			r["taken"].append("Added %s" % CardDB.get_def(cid)["name"])
		"reward_duplicate":
			var di := _deck_index(p, cmd)
			if di == -1:
				return "Choose a card in your deck."
			var did: int = int(decks[p][di])
			# O29 (owner feedback 2026-12-07): "Duplicating a card that has an upgrade copies the upgrade": the new
			# copy carries the duplicated copy's upgrades (was a plain copy).
			_append_card(p, did, deck_upgrades[p][di])
			# Owner, 10 Dec 2026: the chosen list shows the copy's upgrades too ("Duplicated Krakeshin: Vitality").
			var dup_ups: Array = (deck_upgrades[p][deck_upgrades[p].size() - 1] as Array).map(func(k): return CardUpgrades.display_name(String(k)))
			r["taken"].append("Duplicated %s" % CardDB.get_def(did)["name"] + (": " + ", ".join(dup_ups) if not dup_ups.is_empty() else ""))
		"reward_upgrade":
			var ui := _deck_index(p, cmd)
			if ui == -1:
				return "Choose a card in your deck."
			var avail := CardUpgrades.available(int(decks[p][ui]), deck_upgrades[p][ui], is_campaign())
			if avail.is_empty():
				return "That card has every upgrade it can have."
			r["upgrade_offer"] = _draw_offer(avail, CardUpgrades.offer_count())
			r["upgrade_index"] = ui
			r["pending_kind"] = "upgrade"
		"reward_upgrade_pick":
			if kind != "upgrade":
				return "Choose a card to upgrade first."
			var j := int(cmd.get("index", -1))
			if j < 0 or j >= r["upgrade_offer"].size():
				return "Invalid upgrade choice."
			var key := String(r["upgrade_offer"][j])
			var ti := int(r["upgrade_index"])
			var tid := int(decks[p][ti])
			deck_upgrades[p][ti] = CardUpgrades.normalise(tid, deck_upgrades[p][ti] + [key])
			r["taken"].append("Upgraded %s: %s" % [CardDB.get_def(tid)["name"], CardUpgrades.display_name(key)])
			r["upgrade_offer"] = []
			r["upgrade_index"] = -1
			r["pending_kind"] = ""
		"reward_remove":
			var ri := -1
			if cmd.has("deck_index"):
				ri = _deck_index(p, cmd)
				if ri == -1:
					return "That card is not in your deck."
			else:
				var id2 := int(cmd.get("card_id", -1))
				if not (id2 in decks[p]):
					return "That card is not in your deck."
				ri = _plain_copy_index(p, id2)
			if decks[p].size() <= 1:
				return "Your deck cannot be empty."
			var rid: int = int(decks[p][ri])
			noted["card_id"] = rid            # telemetry records the removed card either way
			decks[p].remove_at(ri)
			deck_upgrades[p].remove_at(ri)
			r["taken"].append("Removed %s" % CardDB.get_def(rid)["name"])
		"reward_basic":
			var eb := _change_basics(p, cmd)
			if eb != "":
				return eb
		"reward_extra_basic":
			# Owner feedback 2026-10-18: one more copy of the deck's basic unit (same Type and Race).
			var bid := deck_basic(decks[p])
			if bid == -1:
				return "You have no basic units to add another of."
			_append_card(p, bid)
			r["taken"].append("Added another %s" % basic_label(bid))
		"reward_heal":
			var top := int(campaign.get("max_hp", 60))
			if campaign_hp >= top:
				return "You are at full HP."
			var before := campaign_hp
			campaign_hp = mini(top, campaign_hp + int(campaign.get("heal", top / 2)))
			r["taken"].append("Healed %d" % (campaign_hp - before))
		"reward_finish":
			if is_campaign():
				r["done"] = true          # the gold left carries on to the next room
			else:
				r["left"] = 0
		_:
			return "Choose a reward."
	if is_campaign() and bool(campaign.get("once_each", false)) and campaign_reward_of(t) in campaign.get("rewards", []):
		r["used"] = (r.get("used", []) as Array) + [campaign_reward_of(t)]
	r["left"] = int(r["left"]) - cost
	r["pending"] = String(r["pending_kind"]) != ""
	if is_campaign():
		campaign_gold = int(r["left"])
		if r["done"]:
			_log("%s leaves the rewards." % names[p])
	elif r["left"] <= 0 and not r["pending"]:
		r["done"] = true
		_log("%s finishes choosing rewards." % names[p])
	note("reward", {"p": p, "t": t, "cmd": noted, "offer": r["offer"].duplicate(), "deck": decks[p].duplicate(), "done": r["done"]})
	if rewards[0]["done"] and rewards[1]["done"]:
		if is_campaign():
			stage = STAGE_OVER            # the room is done: back to the map
			note("series_over", {})
		else:
			stage = STAGE_FIRST
			first_chosen = false
			duel_ready = [false, false]
	checkpoint.emit()
	return ""


## Rewards v2: the points each reward kind costs (REWARD_COST_DEFAULTS overridden by cfg `reward_costs`).
func reward_costs() -> Dictionary:
	var out := REWARD_COST_DEFAULTS.duplicate()
	var c = cfg.get("reward_costs", {})
	if c is Dictionary:
		for k in out:
			if c.has(k) and (c[k] is int or c[k] is float):
				out[k] = maxi(0, int(c[k]))
	return out


## Rewards v2: the cards Add a card may take: every offerable non-basic card, Extra Deck included, in
## catalogue order (ids only; a client has CardDB).
static func choose_pool() -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if String(d["category"]) != "basic_unit" and is_offerable(id):
			out.append(id)
	return out


## The command's `deck_index` when it names a copy in seat p's deck, else -1.
func _deck_index(p: int, cmd: Dictionary) -> int:
	var raw = cmd.get("deck_index", -1)
	if not (raw is int or raw is float):
		return -1
	var i := int(raw)
	return i if i >= 0 and i < decks[p].size() else -1


## The copy of card `id` a by-id removal takes: the first one without upgrades, else the first.
func _plain_copy_index(p: int, id: int) -> int:
	for i in decks[p].size():
		if int(decks[p][i]) == id and deck_upgrades[p][i].is_empty():
			return i
	return decks[p].find(id)


## Appends a copy of card `id` to seat p's deck, plain unless `ups` (upgrade keys) is given.
func _append_card(p: int, id: int, ups: Array = []) -> void:
	decks[p].append(id)
	deck_upgrades[p].append(CardUpgrades.normalise(id, ups.duplicate()))


## Sets seat p's deck (every copy plain unless `ups` says otherwise) and lines the upgrades up with it.
func _set_deck(p: int, ids: Array, ups: Array = []) -> void:
	decks[p] = ids.duplicate()
	deck_upgrades[p] = ups.duplicate(true)
	_normalise_upgrades(p)


## Pads or truncates deck_upgrades[p] to decks[p] and cleans every entry (CardUpgrades.normalise).
func _normalise_upgrades(p: int) -> void:
	var src = deck_upgrades[p]
	if not (src is Array):
		src = []
	var out := []
	for i in decks[p].size():
		out.append(CardUpgrades.normalise(int(decks[p][i]), src[i] if i < src.size() else []))
	deck_upgrades[p] = out


## The basic unit an "Add a basic unit" reward copies: the deck's most common basic unit (the
## first of them in the deck on a tie), or -1 when the deck has none.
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


## F06-04 "Change basic units": EVERY basic unit in p's deck becomes the chosen variant in one
## step. cmd: {"t": "reward_basic", "to_type": Type, "to_race": Race}. A pre-F06-04 command with
## `from_id` is still accepted: an omitted race then keeps that unit's Race (otherwise the Race of
## the deck's first basic unit). A change that would alter nothing is refused.
func _change_basics(p: int, cmd: Dictionary) -> String:
	var idx := []
	for i in decks[p].size():
		if CardDB.get_def(decks[p][i])["category"] == "basic_unit":
			idx.append(i)
	if idx.is_empty():
		return "You have no basic units to change."
	var race := String(cmd.get("to_race", ""))
	if race == "":
		var from_id := int(cmd.get("from_id", -1))
		var src: int = decks[p][idx[0]]
		if from_id in decks[p] and CardDB.get_def(from_id)["category"] == "basic_unit":
			src = from_id
		race = String(CardDB.get_def(src)["race"])
	var to_id := basic_for(String(cmd.get("to_type", "")), race)
	if to_id == -1:
		return "Choose a Type and a Race for your basic units."
	var deck: Array = decks[p]
	if idx.all(func(i): return deck[i] == to_id):
		return "Your basic units are already %s. Choose a different Type or Race." % basic_label(to_id)
	for i in idx:
		deck[i] = to_id
	rewards[p]["taken"].append("Changed %d basic unit%s to %s" % [idx.size(), "" if idx.size() == 1 else "s", basic_label(to_id)])
	_log("%s changes their basic units to %s." % [names[p], basic_label(to_id)])
	return ""


## The basic unit with the requested Type and Race (default: the same Race), or -1.
static func basic_variant(from_id: int, to_type: String, to_race: String = "") -> int:
	var src := CardDB.get_def(from_id)
	var race: String = to_race if to_race != "" else String(src["race"])
	for d in CardDB.all():
		if d["category"] == "basic_unit" and d["race"] == race and d["type"] == to_type:
			return d["id"]
	return -1


## Who-goes-first stage (G05). "first_player" {who}: the loser of the last game chooses, and may
## change the choice until they are ready. "start_duel": the seat is ready for the next duel (the
## loser only after choosing). The duel starts once the choice is made and both seats are ready.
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
		_log("%s chose %s to go first." % [names[last_loser], names[first_player]])
		_start_game()
	return ""


# ---------------------------------------------------------------- views

func view_for(p: int) -> Dictionary:
	var v := {"you": p, "stage": stage, "scores": scores.duplicate(), "game_no": game_no,
		"best_of": cfg["best_of"], "names": names.duplicate(), "series_log": series_log.duplicate(),
		"history": history.duplicate(true), "last_loser": last_loser, "deck_mode": seat_deck_mode(p),
		"deck_modes": [seat_deck_mode(0), seat_deck_mode(1)],
		"deck_ready": deck_ready.duplicate(), "deck_name": deck_names[p], "forfeit_by": forfeit_by,
		"save_id": save_id, "at_checkpoint": at_checkpoint(), "tel_ids": telemetry_ids.duplicate(),
		"mode": String(cfg.get("mode", "")), "bot_deck_pick": bot_deck_pick(),
		"cosmetics": [seat_cosmetics(0), seat_cosmetics(1)]}
	if is_campaign() and p == 0:
		# The run's HP and gold for the rewards page and the in-game menu (the player's own seat only).
		v["campaign"] = {"kind": String(campaign.get("kind", "")), "hp": campaign_hp, "max_hp": int(campaign.get("max_hp", 60)),
			"gold": campaign_gold, "heal": int(campaign.get("heal", 30)), "room": String(campaign.get("room_kind", "")),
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
					# A mixed lobby: the locked-in deck seat waits on the drafting seat; only its progress is shown
					# (not while choosing: each pick would rebuild the deck page).
					v["opponent_draft"] = _draft_progress(1 - p)
			else:
				v["draft"] = _draft_view(p)
		STAGE_REWARDS:
			var r: Dictionary = rewards[p]
			var types := []
			for cat in reward_types():
				if not reward_pool(cat).is_empty():
					types.append(cat)
			var races := basic_races()
			v["rewards"] = {"left": r["left"], "done": r["done"], "taken": r["taken"].duplicate(),
				"offer": r["offer"].map(func(i): return card_summary(i)), "pending": r.get("pending", false),
				"offer_type": r.get("offer_type", ""), "types": types,
				"opponent_done": rewards[1 - p]["done"], "basic_types": CardDB.ELEMENTS, "basic_races": races,
				"basic_options": basic_options(),
				# Rewards v2 (design/quick-specs/rewards-v2-upgrades.md).
				"costs": reward_costs(), "choose_ids": choose_pool(), "pending_kind": String(r.get("pending_kind", "")),
				"upgrade_offer": r.get("upgrade_offer", []).map(func(k): return CardUpgrades.info(String(k))),
				"upgrade_index": int(r.get("upgrade_index", -1))}
			if is_campaign():
				v["rewards"]["kinds"] = (campaign.get("rewards", []) as Array).duplicate()
				v["rewards"]["spoils"] = (r.get("spoils", []) as Array).map(func(i): return card_summary(int(i)))
				v["rewards"]["spoils_taken"] = bool(r.get("spoils_taken", false))
				v["rewards"]["hp"] = campaign_hp
				v["rewards"]["max_hp"] = int(campaign.get("max_hp", 60))
				v["rewards"]["heal"] = int(campaign.get("heal", 30))
				# A rest site (owner, 10 Dec 2026 b, #10): its room kind and the rewards already taken this visit.
				v["rewards"]["room"] = String(campaign.get("room_kind", ""))
				v["rewards"]["used"] = (r.get("used", []) as Array).duplicate()
		STAGE_FIRST:
			v["next"] = {"first_chosen": first_chosen, "first_player": first_player if first_chosen else -1,
				"you_ready": duel_ready[p], "opponent_ready": duel_ready[1 - p]}
	if stage in [STAGE_REWARDS, STAGE_FIRST, STAGE_OVER, STAGE_DECKS]:
		# Rewards v2: each entry names its copy (`deck_index`, what the deck_index commands take) and its
		# upgrade keys.
		var dk := []
		for i in decks[p].size():
			var e := card_summary(int(decks[p][i]))
			e["deck_index"] = i
			e["upgrades"] = (deck_upgrades[p][i] if i < deck_upgrades[p].size() else []).duplicate()
			# Whether Upgrade a card can take this copy here (its restrictions, the campaign-only upgrades).
			e["upgradable"] = not CardUpgrades.available(int(decks[p][i]), e["upgrades"], is_campaign()).is_empty()
			dk.append(e)
		v["deck"] = dk
	return v


## A2: what a spectator of the series sees, oriented to seat `orient`. The match is the spectator
## redaction (MatchView.build_spectator; `as_seat` = the player who allowed this spectator to see
## their cards, or -1). Between duels only public progress is given: no deck lists, starter
## choices, draft offers, reward offers or telemetry ids, so a spectator watches and never picks.
func spectator_view(orient: int, as_seat: int = -1) -> Dictionary:
	var v := {"you": clampi(orient, 0, 1), "stage": stage, "scores": scores.duplicate(), "game_no": game_no,
		"best_of": cfg["best_of"], "names": names.duplicate(), "series_log": series_log.duplicate(),
		"history": history.duplicate(true), "last_loser": last_loser, "deck_mode": cfg["deck_mode"],
		"deck_modes": [seat_deck_mode(0), seat_deck_mode(1)],
		"deck_ready": deck_ready.duplicate(), "forfeit_by": forfeit_by, "save_id": save_id,
		"at_checkpoint": at_checkpoint(), "mode": String(cfg.get("mode", "")), "spectator": true,
		"cosmetics": [seat_cosmetics(0), seat_cosmetics(1)]}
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


## Seat p's draft: its basic unit (and the Type and Race choices), the picks left per category,
## the open category and its offer. Of the other seat only the progress is shown, never its
## offer or picks (hidden info).
func _draft_view(p: int) -> Dictionary:
	_ensure_offer(p)
	var st: Dictionary = draft[p]
	var quota: Dictionary = cfg["draft"]["quota"]
	var dcat: String = st["current"]
	return {"setup_done": true, "categories": draft_order_default(quota), "left": st["left"].duplicate(),
		"basic": card_summary(st["basic"]) if st["basic"] != -1 else {},
		"basic_copies": int(cfg["draft"]["basic_copies"]), "basic_options": basic_options(),
		"basic_types": CardDB.ELEMENTS, "basic_races": basic_races(),
		"labels": DRAFT_LABELS.duplicate(),
		"step": st["step"], "total": st["total"], "complete": draft_complete(p),
		"category": dcat, "category_label": DRAFT_LABELS.get(dcat, dcat.capitalize()),
		"quota": quota.duplicate(),
		"composition": draft_composition_text(quota),
		"offer": st["offer"].map(func(i): return card_summary(i)), "picked": st["picked"].map(func(i): return card_summary(i)),
		"bonus": int(st.get("bonus", -1)), "bonus_options": draft_bonus_options(),   # rewards v2: draft bonus card
		"opponent": _draft_progress(1 - p)}


## Seat `p`'s public draft progress (the other seat's view): {} when that seat does not draft (a mixed lobby).
func _draft_progress(p: int) -> Dictionary:
	var st: Dictionary = draft[p]
	if seat_deck_mode(p) != "draft" or st.is_empty():
		return {}
	return {"setup_done": true, "step": st["step"], "total": st["total"], "complete": draft_complete(p)}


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
		"text": MatchView._rules_text(d), "support": CardScripts.support_status(id)}
