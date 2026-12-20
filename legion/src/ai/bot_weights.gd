class_name BotWeights
extends RefCounted
## Every weight and budget of the bot's judgement, from data/bot_config.json. Each BotBrain owns one (its planner,
## forecast, drafter and quick stand-in share it), so nothing a worker thread reads can change under it. The values
## live only in the data file: its keys are the property names below, grouped in sections for the reader. Adding a
## weight is one property here and one line there.
##
## tune() overrides weights by name for the brains made after it: the arenas' and the tests' hook, unused by the game.

const PATH := "res://data/bot_config.json"
## The bot's difficulty levels, easiest first, and the one played when none is chosen. A level is the weights it changes
## (data file, "levels").
const LEVELS := ["easy", "normal", "hard", "expert"]
const DEFAULT_LEVEL := "hard"

# ---------------------------------------------------------------- BotBrain: choosing a move

## Score a move must beat moving on by before the bot makes it.
var margin: float
## Random jitter added to each score (variety between games; deterministic for a seed).
var jitter: float
## Whole-turn planning and deep Trap answers; off: the one-move search of BotBrain.best_action.
var deep: bool
## How many of the best first moves get a follow-up search, and how far a move's score moves to its best follow-up's.
var two_step: int
var two_step_blend: float
## The quick stand-in's (BotBrain.fast): how deep its choices inside a move are (1 tries each option, 2 uses quick rules),
## and how many first moves get a follow-up search.
var quick_depth: int
var quick_two_step: int
## Cap on look-ahead copies per decision, and the hard brake: past `hard_sims` every further choice uses quick rules.
var max_sims: int
var hard_sims: int
## Most options of one prompt tried on copies, and most combinations of a multi-select.
var max_options: int
var max_combos: int

# ---------------------------------------------------------------- BotBrain.evaluate: the position score

var w_hp: float
## HP on a danger curve (BotBrain.hp_value): the last HP count most; no HP left in the forecast costs `lethal_forecast`.
var danger: float
var danger_scale: float
var lethal_forecast: float
var w_power: float
var w_set: float
## A Hand card while it can still be played this turn, an opposing Hand card, a retained card, an unspent AP.
var w_hand: float
var w_hand_opp: float
var w_retain: float
var w_ap: float
## A back-row unit with no unit in front of it: as exposed as a front unit, and it blocks a protected zone.
var w_back_exposed: float
## Weight of the bot's follow-up turn in the forecast (further away, less certain) and the bound of its value.
var follow_w: float
var follow_cap: float
## Share of its worth a unit the forecast expects to be destroyed still counts for: the line is not a certainty, and the
## opponent must spend an attack on it. At 0 a blocker summoned with spare AP looks no better than discarding the card.
var destroyed_unit_share: float
## A campaign enemy's main card on its Field and in its Hand, and the most units sacrificed in a turn to afford it.
var w_star: float
var w_star_hand: float
var star_max_sacrifices: int

# ---------------------------------------------------------------- BotForecast: units and battles

## Worth of a unit: presence, per ATK, per DEF, per status stack (at most `status_cap` of each), per Rune, an effect.
var w_unit: float
var w_atk: float
var w_def: float
var w_status: float
var status_cap: float
var w_rune: float
var w_effect: float
## Value of one HP in a battle.
var hpw: float
## Share of a protected unit's worth credited for destroying its protector.
var expose_w: float
## An attack that brings the defender to 0 HP.
var lethal: float
## Share of the waiting attackers' ATK credited for destroying the last opposing unit (they may then attack directly).
var open_field_w: float
## Share of its value an attack keeps when the attacker is Blind (its target is random).
var blind_share: float
## Tie-break per ATK of the attacker: of two equal results the weaker unit attacks first.
var economy: float
## Smallest attack value worth making.
var min_gain: float
## The ordinary unit a side is expected to summon next turn, and how many (never more than its free zones).
var virtual_atk: int
var virtual_def: int
var virtual_worth: float
var virtual_count: int

# ---------------------------------------------------------------- BotStance.offense: the best attack of one unit

var offense_unit: float
var offense_atk: float
var offense_def: float
var offense_hp: float
var offense_direct: float
var offense_protected: float
var offense_lethal: float
var offense_cap: float

# ---------------------------------------------------------------- BotBrain.stance_guard and value trades

## A unit that will not attack goes to Defense when its expected loss to the opponent's next turn drops by more.
var guard_margin: float
## Most distinct likely summons (by ATK and Type) weighed in the threat estimate.
var guard_threats: int
## Material shortfall (unit-worth points) still counted as an even trade.
var trade_slack: float
## How much better (look-ahead score) a losing trade must be than not trading: about the noise of the world test.
var trade_margin: float
## Material worth of a Power placed, per AP of its cost (on top of `w_power`). Set Spells and Traps get no such credit:
## the look-ahead measures what they do against the opponent's likely reply.
var trade_card_ap: float

# ---------------------------------------------------------------- BotPlanner: whole-turn plans

## Whether the one-move search's own line for the turn is always tested too.
var greedy: bool
## Positions kept per phase at each step of the beam search, and the most moves in one plan.
var beam: int
var max_steps: int
## The best complete plans raced (a second plan in the same turn uses the replan value), at most `per_idea` of them with
## the same idea (the same cards played), and the best of `other_ideas` further ideas.
var plans: int
var replan_plans: int
var per_idea: int
var other_ideas: int
## Cost of each move a plan makes (moving on is free): on a tie the bot makes no pointless moves.
var move_cost: float
## Copies the beam search may make for one plan.
var plan_sims: int
## The Expert bot's: it sees the opponent's Hand, face-down cards and deck, with the cards they draw next (a Hand is
## discarded at the end of its turn, so on the bot's turn those are what they will play), and its own Draw's order. False: it plays only on what its seat may see.
var sees_all: bool
## Longest a decision may take (ms) before the bot settles for the best found so far (0: no limit). It stops proposing at
## half of it. Normally the budgets end the thinking before; where they do not, the decision depends on the computer's
## speed.
var time_cap_ms: int
## How much better (chance to win) a losing trade must be than the best plan without one.
var trade_margin_win: float
## How much more often a plan must win to be played instead of one that does the same and plays more cards.
var idle_margin: float

# ---------------------------------------------------------------- BotRace, BotPlayout: plans played on in possible worlds

## Per round, the most openings still in the race and the playouts each of them gets: a turn's first plan, a second plan
## in the same turn, the answer to a Trap prompt.
var race_keep: Array
var race_plays: Array
var replan_keep: Array
var replan_plays: Array
var trap_keep: Array
var trap_plays: Array
## Turns a playout plays on after the bot's plan before the position is judged instead.
var playout_turns: int
## Playouts the position score alone counts for.
var prior_playouts: float
## Chance to win a point of position score is worth between plans that win about as often: with the game all but won (or
## lost) the playouts no longer tell them apart, and the bot still makes the plain good move.
var score_tiebreak: float
## Most worker threads a race uses (never more than half the computer's).
var threads: int

# ---------------------------------------------------------------- BotReads: the opponent's face-down cards

## How likely a face-down card still is to be a Trap that could have answered the bot's move and was not used (1: no
## reading).
var missed_trap: float

# ---------------------------------------------------------------- BotWorlds: guessing hidden cards

## Chance a face-down card is one of the known Spells / Traps the opponent has not shown again.
var known_set_share: float
## Share of each category in a Main Deck, and the floor of a category's weight once its expected count is used up.
var deck_share: Dictionary
var share_floor: float
## Weights of a card in the Hand or Draw: an id they used, a shared Race or Type, any other, their seen basic unit.
var guess_seen: float
var guess_shared: float
var guess_other: float
var guess_basic_seen: float
## Weights for a face-down card: a Trap they have shown, any other Trap, any other Spell.
var guess_trap_seen: float
var guess_trap: float
var guess_spell: float

# ---------------------------------------------------------------- BotSynergy: one card's worth

## Weight of DEF against ATK (attacking wins games; DEF only holds).
var card_def_w: float
## Stats assumed for a unit printed with variable ones: a Main Deck unit, an Extra Deck unit.
var card_var_main: float
var card_var_extra: float
## Factors of an effect: every turn (On Field, Power, Ongoing), on leaving the Field, a Trap's, partly implemented.
var card_repeat: float
var card_leave: float
var card_trap: float
var card_partial: float
## Bounds of one card's effect estimate.
var card_effect_min: float
var card_effect_max: float
## Worth of a Spell, Trap or Power before its effect (it takes a play like any card).
var card_nonunit: float
## Worth of a Domain Tesseract line that locks something.
var card_domain_lock: float

# ---------------------------------------------------------------- BotDeckScore: one deck's worth

## Deck score points per unit of log-odds the bot learned a deck's cards are worth (BotLessons.deck_worth).
var lesson_deck: float

## Own turns a game lasts, roughly: the weight of one turn's value.
var turns: float
## Value lost when a unit is sacrificed for the +1 AP that pays for a bigger play.
var sac_penalty: float
## Sample hands drawn per deck (a fixed, seeded set per deck size).
var hand_samples: int
## Times per game an Extra Deck card is summoned when its route is open, and the share of the previous one's worth each
## further Extra Deck card adds (only one or two such summons happen per game and they share materials).
var extra_uses: float
var extra_decay: float
## Fusion route: chance an enabler is at hand = 1 - fusion_miss ^ (enabler strength in the deck); matching Main Deck
## units for a material to be reliably on the Field.
var fusion_miss: float
var mat_need: float
## Arcane route: chance = 1 - exp(-rune_k * Rune supply / Runes needed).
var rune_k: float
## Spirit route: AP-cost units in the Main Deck beyond the Spirit cost for a reliable exact total.
var spirit_slack: float
## Synergy per copy of the caring card, the supporting cards that saturate it, and the share of the saturation below
## which a want is a penalty (a Dragon payoff with no Dragons).
var race_syn: float
var type_syn: float
var want_syn: float
var syn_sat: float
var want_center: float
## Domain Tesseract: synergy per copy in a one-Type (one-Race) deck, the same penalty at an even split.
var mono_syn: float
## Penalty per Basic unit of a card that destroys Basic units.
var anti_basic: float
## Share of Mark of Desire's worth kept in a deck with 0 Cost cards (its Ongoing forbids playing them).
var no_zero_keep: float
## Main Deck Unit share below which the deck cannot hold the board, and the penalty per missing share.
var min_unit_share: float
var unit_short: float
## Weight of answers to what the opponent has shown, per answer strength and share.
var memory_w: float
## Upgrades: Innate per point of play value above the deck's mean, the others per play of their card.
var upg_innate: float
var upg_economy: float
var upg_vitality: float
var upg_empower: float
var upg_per_play: Dictionary
## Stand-ins for a future draft pick: {"value", "cost", "ap_gain", "unit"}.
var filler_unit: Dictionary
var filler_other: Dictionary

# ---------------------------------------------------------------- BotDrafter: draft and rewards

## Smallest Main Deck the bot thins its deck down to (a thin deck draws its best cards more often, but runs out).
var min_main: int
## Options of each reward kind kept for the reward plan.
var plan_top: int
## Share of the previous one each repeat of the same "Draft a card" type in a plan is worth.
var draft_repeat: float
## Structure decks whose score is within this share of the player's deck's count as a match for it.
var match_tolerance: float

static var _data: Dictionary = {}
static var _levels: Dictionary = {}
static var _tuned: Dictionary = {}


func _init() -> void:
	var values := data()
	for key in values:
		set(key, values[key])
	for key in _tuned:
		set(key, _tuned[key])


## The weights of difficulty `level` (an unknown one plays as DEFAULT_LEVEL).
static func for_level(level: String) -> BotWeights:
	var out := BotWeights.new()
	var changes: Dictionary = _levels.get(level, _levels.get(DEFAULT_LEVEL, {}))
	for key in changes:
		if not _tuned.has(key):
			out.set(key, changes[key])
	return out


## Every weight of the data file by name (read once; keys starting with "_" are notes).
static func data() -> Dictionary:
	if _data.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not (raw is Dictionary):
			push_error("bot_config.json is missing or malformed")
			return {}
		_levels = raw["levels"]
		raw.erase("levels")
		var out := {}
		for section: Dictionary in raw.values().filter(func(v: Variant) -> bool: return v is Dictionary):
			for key: String in section:
				if not key.begins_with("_"):
					out[key] = section[key]
		out.make_read_only()
		_data = out
	return _data


## Overrides weights by name (any case), e.g. {"FOLLOW_W": 0.5, "beam": 2}, for the brains made from now on. Returns
## the names it did not know.
static func tune(values: Dictionary) -> Array:
	var unknown := []
	for key: String in values:
		if data().has(key.to_lower()):
			_tuned[key.to_lower()] = values[key]
		else:
			unknown.append(key)
	return unknown


## Takes back every tune().
static func untune() -> void:
	_tuned.clear()
