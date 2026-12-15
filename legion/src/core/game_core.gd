class_name GameCore
extends RefCounted
## Deterministic game state plus low-level helpers (zones, stats, statuses, HP, log).
## No Godot nodes or UI. Card instances are plain Dictionaries so they can be
## snapshotted, redacted and sent over the network without custom serialisation.

const UNIT_SLOTS := 6
const BACKROW_SLOTS := 3
const POWER_SLOTS := 4
const START_HP := 60
const BASE_AP := 2
const BASE_DRAW := 4

const PHASE_MAIN1 := "main1"
const PHASE_BATTLE := "battle"
const PHASE_MAIN2 := "main2"
const PHASE_END := "end"
const PHASE_OVER := "over"

## Uid -> instance Dictionary.
var cards: Dictionary = {}
## 2 player Dictionaries.
var players: Array = []
## Global turn counter, 1-based.
var turn: int = 0
## Active player index.
var active: int = 0
## Current phase.
var phase: String = PHASE_MAIN1
## Winning seat, or -1.
var winner: int = -1
## Random source.
var rng := RandomNumberGenerator.new()
## {seq, pub, priv:{player:text}}.
var log_entries: Array = []
## J31 (performance): MatchView.log_for's per-viewer cache of the redacted rows of settled log entries
## (every entry but the last). Presentation only: never part of the rules state, a save or a clone.
var log_view_cache: Dictionary = {}
## Match configuration.
var config: Dictionary = {}
## 2026-12-02 (log privacy review): the effect frame whose op is running (EffectEngine._exec), or {}. While
## its card is hidden from the opponent (see frame_source_hidden), add_log keeps that card's name, carried by
## the frame's label, out of the public text: the label reads "a hidden card" for everyone but the
## frame's controller. Presentation only, never rules state.
var log_frame: Dictionary = {}
## Sneaky Snunday: turn during which reversals were played.
var reversal_turn: int = -1
## S-01: copies played that turn; an even count cancels out.
var reversal_count: int = 0
## Freaky Funday: turn during which it was played.
var swap_turn: int = -1
## Copies played that turn; an even count cancels out (also for card effects, see swap_active).
var swap_count: int = 0
## Units whose ATK/DEF are switched this turn (uid -> true). Their modifiers from before the
## switch carry "pre_swap"; later ones were already switched as they were applied.
var swapped: Dictionary = {}
var _next_log_seq: int = 1
## Optional telemetry observer (TelemetryCollector): it only reads, the rules never depend on it,
## and clone_for_sim() does not copy it, so look-ahead copies stay silent.
var observer: Object = null
## Optional local statistics observer (StatsObserver), same contract; clone_for_sim() skips it too.
var stats_observer: Object = null
## Bot memory (owner, 8 Dec 2026): what each seat has seen of its opponent's cards, as a player at the
## table would remember it. seen[p] maps the uid of each card of p's opponent whose identity p has seen
## (on the Field, resolving, face up or revealed) to its card id; a card shuffled back into its Draw
## leaves it (its place is lost). seen_ever[p] keeps every such card of this game. Rules never read
## them; only the live match updates them (look-ahead copies have track_seen false).
var seen: Array = [{}, {}]
var seen_ever: Array = [{}, {}]
var track_seen: bool = true
## Game history (owner, 10 Dec 2026 b, #13): the cards each seat played this game, card id -> plays (the live match
## only: look-ahead copies have track_seen false). Series.mvp_of reads it when the game ends; rules never do.
var played: Array = [{}, {}]
## Card collection (10 Dec 2026): the Extra Deck units each seat summoned from its Extra Deck this game, card id ->
## summons (live match only). With `played` it is a seat's card mastery "plays" (MatchView "mastery_plays").
var summoned_extra: Array = [{}, {}]


## Reports a committed rules event to the telemetry observer, if any. No effect on play.
func note(kind: String, data: Dictionary) -> void:
	if kind == "play" and track_seen and cards.has(int(data.get("uid", -1))):
		var pp := int(data.get("p", -1))
		if pp == 0 or pp == 1:
			var cid := int(cards[int(data["uid"])]["id"])
			played[pp][cid] = int(played[pp].get(cid, 0)) + 1
	elif kind == "summon" and track_seen and String(data.get("from", "")) == "extra" and cards.has(int(data.get("uid", -1))):
		var sp := int(data.get("p", -1))
		if sp == 0 or sp == 1:
			var sid := int(cards[int(data["uid"])]["id"])
			summoned_extra[sp][sid] = int(summoned_extra[sp].get(sid, 0)) + 1
	if observer != null:
		observer.on_core_event(self, kind, data)
	if stats_observer != null:
		stats_observer.on_core_event(self, kind, data)


# ---------------------------------------------------------------- setup

func _new_player(index: int) -> Dictionary:
	var units := []
	units.resize(UNIT_SLOTS)
	units.fill(-1)
	var backrow := []
	backrow.resize(BACKROW_SLOTS)
	backrow.fill(-1)
	var powers := []
	powers.resize(POWER_SLOTS)
	powers.fill(-1)
	return {
		# Owner, 10 Dec 2026 (b) #12: "your health should never be able to go above your max health". `max_hp` is this
		# seat's maximum in this game (START_HP; cfg "start_hp" / "max_hp"; a campaign room sets the run's max_hp and
		# the enemy's starting HP); change_hp never heals past it.
		"index": index, "hp": START_HP, "max_hp": START_HP, "ap": 0, "ap_start": 0, "ap_peak": 0, "ap_next": [], "delayed": [],
		# D13: turn on which this player chose "Skip for the rest of this turn" for Traps (-1: none).
		"trap_pass_turn": -1,
		# J6 (owner feedback 2026-10-22): this seat's Trap response prompts (EffectEngine.TRAP_PROMPT_*).
		"trap_prompts": "eligible",
		# Player effects that last until the start of this player's next turn (Snow Tiger Paladin):
		# effect name -> the turn it was applied (see turn_effect_active).
		"turn_fx": {},
		# 2026-12-02 Obsessive Gratification (229): player-wide cost changes of this player's cards in Hand,
		# each {"n", "turn"} and live only on that turn (see current_cost / hand_cost_turn).
		"cost_all_t": [],
		"units": units, "backrow": backrow, "powers": powers,
		"hand": [], "draw": [], "spent": [], "exhaust": [], "extra": [],
		"name": "Player %d" % (index + 1),
	}


## Creates a fresh instance for a definition id. Uids are drawn randomly so they
## carry no information about deck order.
func _create_instance(def_id: int, owner: int) -> int:
	var uid := rng.randi_range(1000, 999999)
	while cards.has(uid):
		uid = rng.randi_range(1000, 999999)
	cards[uid] = {
		"uid": uid, "id": def_id, "owner": owner, "ctl": owner,
		"zone": "draw", "slot": -1, "face_up": false, "stance": "atk",
		"st": {}, "runes": 0, "mods": [], "cost_p": 0, "cost_t": [],
		"summoned_turn": -1, "summoned_phase": "", "attacked_turn": -1, "moved_turn": -1, "opt": {},
		"type_o": null, "race_o": null, "base_atk": null, "base_def": null,
		"orig_slot": -1, "control_until": -1, "set_turn": -1,
		# L11: id of the card whose art this unit shows while on the Field (Shapeshifter Loak / Mimic
		# copying a unit's form), or null for its own art. Cleared when it leaves the Field.
		"art_o": null,
		# Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): the deck copy's
		# upgrade keys (CardUpgrades) and the ones already used this game (each fires once per game).
		"upgrades": [], "upgrades_used": [],
	}
	return uid


# ---------------------------------------------------------------- lookups

## Instance dictionary of card uid.
func c(uid: int) -> Dictionary:
	return cards[uid]


## Definition of card uid.
func d(uid: int) -> Dictionary:
	return CardDB.get_def(cards[uid]["id"])


## The other player.
func opp(p: int) -> int:
	return 1 - p


## Name of card uid.
func name_of(uid: int) -> String:
	return d(uid)["name"]


## Category of card uid.
func category(uid: int) -> String:
	return d(uid)["category"]


## True if uid is a unit card.
func is_unit(uid: int) -> bool:
	return CardDB.is_unit_category(category(uid))


## True if uid is an Extra-pile card.
func is_extra(uid: int) -> bool:
	return CardDB.is_extra_category(category(uid))


## True if uid is on the field.
func on_field(uid: int) -> bool:
	return cards.has(uid) and cards[uid]["zone"] in ["unit", "backrow", "power"]


## True if uid is a unit on the field.
func unit_on_field(uid: int) -> bool:
	return cards.has(uid) and cards[uid]["zone"] == "unit"


## Player p's pile / zone list.
func pile(p: int, zone: String) -> Array:
	return players[p][zone]


## Unit uids on player p's field.
func field_units(p: int) -> Array:
	var out := []
	for uid in players[p]["units"]:
		if uid != -1:
			out.append(uid)
	return out


## All units on the field, active player first.
func all_field_units() -> Array:
	return field_units(active) + field_units(opp(active))


## Trap/Spell uids on player p's field.
func backrow_cards(p: int) -> Array:
	return players[p]["backrow"].filter(func(u): return u != -1)


## Power uids on player p's field.
func power_cards(p: int) -> Array:
	return players[p]["powers"].filter(func(u): return u != -1)


## All cards on player p's field.
func field_cards(p: int) -> Array:
	return field_units(p) + backrow_cards(p) + power_cards(p)


## Column of a unit slot.
static func slot_col(slot: int) -> int:
	return slot % 3


## Row of a unit slot.
static func slot_row(slot: int) -> int:
	return slot / 3   # 0 = front, 1 = back


## Slots touching `slot` (including diagonals).
static func adjacent_slots(slot: int) -> Array:
	var out := []
	for s in range(UNIT_SLOTS):
		if s != slot and absi(slot_col(s) - slot_col(slot)) <= 1 and absi(slot_row(s) - slot_row(slot)) <= 1:
			out.append(s)
	return out


## Column of the card uid.
func column_of(uid: int) -> int:
	return slot_col(cards[uid]["slot"])


## Back-row units are protected while the front-row zone in the same column is occupied.
func is_protected(uid: int) -> bool:
	var inst: Dictionary = cards[uid]
	if inst["zone"] != "unit" or slot_row(inst["slot"]) == 0:
		return false
	return players[inst["ctl"]]["units"][slot_col(inst["slot"])] != -1


## The front-row unit protecting this back-row unit, or -1.
func protector_of(uid: int) -> int:
	if not is_protected(uid):
		return -1
	return players[cards[uid]["ctl"]]["units"][column_of(uid)]


## The back-row unit this front-row unit protects, or -1.
func protected_by(uid: int) -> int:
	var inst: Dictionary = cards[uid]
	if inst["zone"] != "unit" or slot_row(inst["slot"]) != 0:
		return -1
	return players[inst["ctl"]]["units"][inst["slot"] + 3]


## Units adjacent to unit uid.
func adjacent_units(uid: int) -> Array:
	var inst: Dictionary = cards[uid]
	var out := []
	for s in adjacent_slots(inst["slot"]):
		var other: int = players[inst["ctl"]]["units"][s]
		if other != -1:
			out.append(other)
	return out


## Empty unit slots of player p.
func free_unit_slots(p: int) -> Array:
	var out := []
	for s in range(UNIT_SLOTS):
		if players[p]["units"][s] == -1:
			out.append(s)
	return out


## Empty Trap/Spell slots of player p.
func free_backrow_slots(p: int) -> Array:
	var out := []
	for s in range(BACKROW_SLOTS):
		if players[p]["backrow"][s] == -1:
			out.append(s)
	return out


## Empty Power slots of player p.
func free_power_slots(p: int) -> Array:
	var out := []
	for s in range(POWER_SLOTS):
		if players[p]["powers"][s] == -1:
			out.append(s)
	return out


# ---------------------------------------------------------------- what each seat has seen

## Records every card now public in `seen` / `seen_ever` of its owner's opponent, and forgets the
## place of a seen card shuffled back into a Draw (see `seen`). Called as effects show and after
## every command, so a Spell seen only while it resolved is remembered too.
func note_seen() -> void:
	if not track_seen:
		return
	for uid in cards:
		var inst: Dictionary = cards[uid]
		var viewer := 1 - int(inst["owner"])
		if viewer < 0 or viewer > 1:
			continue
		if inst["zone"] == "draw":
			seen[viewer].erase(uid)
		elif is_public_card(uid):
			seen[viewer][uid] = int(inst["id"])
			seen_ever[viewer][uid] = int(inst["id"])


# ---------------------------------------------------------------- log

## Adds a log entry. `pub` is shown to both players; `priv` maps a player index to
## the text that player sees instead (used to keep hidden identities private).
func add_log(pub: String, priv: Dictionary = {}) -> void:
	if not log_frame.is_empty() and pub.strip_edges() != "":
		var lab := String(log_frame.get("label", ""))
		if lab != "" and pub.contains(lab) and frame_source_hidden(log_frame):
			var ctl := int(log_frame["ctl"])
			priv = priv.duplicate()
			if not priv.has(ctl):
				priv[ctl] = pub
			var masked := pub.replace(lab, HIDDEN_EFFECT)
			pub = masked.substr(0, 1).to_upper() + masked.substr(1)
	log_entries.append({"seq": _next_log_seq, "turn": turn, "pub": pub, "priv": priv, "fx": []})
	_next_log_seq += 1


## The public stand-in for the label of an effect whose card is hidden from the opponent.
const HIDDEN_EFFECT := "a hidden card"


## Whether the card of effect frame `f` is hidden from its controller's opponent right now, so its label must
## not appear in public log text: a card in a Hand or Draw (a Spell's choices before it is cast), a face-down set
## card, or a frame marked `hidden_src` (the "If this Unit is Tributed" effect of a Spirit Summon material, which
## left its owner's Spent unseen). Destroyed and used cards are not covered: they were public when they left.
func frame_source_hidden(f: Dictionary) -> bool:
	if f.get("hidden_src", false):
		return true
	var src := int(f.get("src", -1))
	if not cards.has(src):
		return false
	var z: String = cards[src]["zone"]
	return z in ["hand", "draw"] or (z == "backrow" and not is_face_up(src))


## Attaches a presentation event to the latest log entry. Effects only reference
## public information (players, board positions, amounts), never hidden identities,
## so clients may animate them; they never affect rules state.
func add_fx(fx: Dictionary) -> void:
	note_seen()
	# Never attach a public effect to a private-only entry (that would reveal its timing).
	if log_entries.is_empty() or log_entries[-1]["pub"] == "":
		add_log(" ")
	log_entries[-1]["fx"].append(fx)


## Card identity for a presentation event: `id` is kept only for the seats in `seen_by`
## (MatchView.log_for strips both fields for every other viewer), so hidden cards stay hidden.
func fx_identity(uid: int, seen_by: Array) -> Dictionary:
	return {"id": d(uid)["id"], "seen_by": seen_by}


## Board position of a field card for presentation events, or {}.
func fx_pos(uid: int) -> Dictionary:
	if not cards.has(uid):
		return {}
	var inst: Dictionary = cards[uid]
	if not (inst["zone"] in ["unit", "backrow", "power"]):
		return {}
	return {"p": inst["ctl"], "zone": inst["zone"], "slot": inst["slot"]}


## Name of player p.
func pname(p: int) -> String:
	return players[p]["name"]


## The possessive of `name` for log and UI text: "Briar's", and for a name ending in s "Tidepool Fishers'" (design
## review m4, 9 Dec 2026, batch 4).
static func possessive(name: String) -> String:
	return name + ("'" if name.to_lower().ends_with("s") else "'s")


## Public label for a card: hidden set cards are never named in public text.
func public_label(uid: int) -> String:
	var inst: Dictionary = cards[uid]
	if inst["zone"] == "backrow" and not is_face_up(uid):
		return "a set Spell/Trap"
	if inst["zone"] in ["hand", "draw", "spent", "exhaust", "extra"]:
		return "a hidden card"
	return name_of(uid)


## Logs text about a card; "§" is replaced by its public label for everyone and by
## its real name for its owner when the card is hidden from the opponent.
func card_log(uid: int, template: String) -> void:
	var pub := template.replace("§", public_label(uid))
	var named := template.replace("§", name_of(uid))
	if pub == named:
		add_log(pub)
	else:
		add_log(pub, {cards[uid]["owner"]: named})


## Whether every player may see this card's identity right now (field, resolving, face-up set).
func is_public_card(uid: int) -> bool:
	if not cards.has(uid):
		return false
	var z: String = cards[uid]["zone"]
	return z in ["unit", "power", "limbo"] or (z == "backrow" and is_face_up(uid))


## True if card uid is face up (a Revealed set card included).
func is_face_up(uid: int) -> bool:
	var inst: Dictionary = cards[uid]
	return inst["face_up"] or bool(inst.get("revealed", false))


## Owner, 10 Dec 2026 (b) #9: "remove reveal as a debuff ... cards that 'reveal' a card should just do what it currently
## does without having it appear as a status". An effect's Reveal turns a set Spell/Trap face up for both players (it
## stays set and can still be activated) until it leaves the Field (_reset_field_state). It is a state of the card, not
## a status: no badge, no stacks, not a Debuff (Cleanse does not remove it), not counted, not in the appendix.
func is_revealed(uid: int) -> bool:
	return cards.has(uid) and bool(cards[uid].get("revealed", false))


## Reveals set card `uid` (a Spell/Trap on the Field; anything else is ignored). Returns true when it was face down
## and is face up now (the caller opens the "st_revealed" window for it). Logs the card and plays the reveal cue.
func reveal_card(uid: int) -> bool:
	if not cards.has(uid) or cards[uid]["zone"] != "backrow" or is_revealed(uid):
		return false
	var was_hidden := not is_face_up(uid)
	cards[uid]["revealed"] = true
	if was_hidden:
		add_log("%s is revealed." % name_of(uid))
		var pos := fx_pos(uid)
		if not pos.is_empty():
			add_fx({"k": "reveal", "at": pos})
	return was_hidden


# ---------------------------------------------------------------- abilities & suppression

## True if unit uid is debilitated.
func is_debilitated(uid: int) -> bool:
	return cards[uid]["st"].get("debilitate", 0) > 0


## Card scripts are looked up through here so suppression applies uniformly.
func script_of(uid: int) -> Dictionary:
	return CardScripts.get_entry(cards[uid]["id"])


## True if a passive flag is active for this unit (on Field and not suppressed).
func has_flag(uid: int, flag: String) -> bool:
	if not on_field(uid) or is_debilitated(uid):
		return false
	return script_of(uid).get("flags", []).has(flag)


## True if any non-suppressed card controlled by p has the flag (Powers, units).
func player_has_flag(p: int, flag: String) -> bool:
	return count_flag(p, flag) > 0


## Number of non-suppressed cards controlled by p with the flag (stacking effects).
func count_flag(p: int, flag: String) -> int:
	var n := 0
	for uid in field_units(p) + power_cards(p):
		if has_flag(uid, flag):
			n += 1
	return n


# ---------------------------------------------------------------- types and stats

## Mirror of Metamorphosis (212, owner 2026-12-03): continuous. While the Power is on the Field every Unit on
## the Field (either side, summoned later too) is the Race last declared with it (`glass_race`, set by
## SpecialOps._op_glass_race); a newer declaration (`glass_at`) replaces an older one, also across copies. When the
## Power leaves the Field the declaration is gone (_reset_field_state) and Races revert. "" while none applies.
func looking_glass_race() -> String:
	var best := ""
	var at := -1
	for p in [0, 1]:
		for pw in power_cards(p):
			if String(cards[pw].get("glass_race", "")) != "" and has_flag(pw, "looking_glass") and int(cards[pw].get("glass_at", 0)) > at:
				best = String(cards[pw]["glass_race"])
				at = int(cards[pw].get("glass_at", 0))
	return best


## Current type of unit uid.
func unit_type(uid: int) -> String:
	var inst: Dictionary = cards[uid]
	# Tyrant's Lantern (179, 2026-11-10): "until the end of this turn: that Unit ... is Fire Type".
	var tt: Dictionary = inst.get("type_t", {})
	if not tt.is_empty() and int(tt["turn"]) == turn and inst["zone"] == "unit":
		return String(tt["type"])
	if inst["type_o"] != null:
		return inst["type_o"]
	return d(uid)["type"]


## Current race of unit uid.
func unit_race(uid: int) -> String:
	var inst: Dictionary = cards[uid]
	if inst["zone"] == "unit":
		var glass := looking_glass_race()
		if glass != "":
			return glass
	if inst["race_o"] != null:
		return inst["race_o"]
	return d(uid)["race"]


## ATK before buffs and statuses.
func base_atk(uid: int) -> int:
	var inst: Dictionary = cards[uid]
	if inst["base_atk"] != null:
		return inst["base_atk"]
	var v = d(uid)["atk"]
	return 0 if v == null else v


## DEF before buffs and statuses.
func base_def(uid: int) -> int:
	var inst: Dictionary = cards[uid]
	if inst["base_def"] != null:
		return inst["base_def"]
	var v = d(uid)["def"]
	return 0 if v == null else v


# ---------------------------------------------------------------- L11 art override, L23 Transform

## L11 (owner feedback 2026-11-05): unit `uid` (Shapeshifter Loak, Mimic) takes on the ARTWORK of the
## unit `from_uid` whose ATK/DEF/Race/Type it copies, for as long as it stays on the Field. Its name,
## frame, text and category stay its own. A copy of a copy shows the art the copied unit shows.
## Presentation fx "copy_form" (public: both units are face up on the Field).
func copy_art(uid: int, from_uid: int) -> void:
	if not unit_on_field(uid) or not cards.has(from_uid):
		return
	var shown := art_id(from_uid)
	if shown == art_id(uid):
		return
	cards[uid]["art_o"] = shown
	var pos := fx_pos(uid)
	if not pos.is_empty():
		add_fx({"k": "copy_form", "at": pos, "id": int(cards[uid]["id"]), "art": shown})


## L11: the card id whose art unit `uid` shows: its art override while on the Field, else its own id.
func art_id(uid: int) -> int:
	var o = cards[uid].get("art_o")
	if o != null and cards[uid]["zone"] == "unit":
		return int(o)
	return int(cards[uid]["id"])


## L23 (owner feedback 2026-11-05): true when unit `uid` may Transform now: a face-up Unit on the Field
## whose card has a Transform section, its effects not suppressed (Debilitate suppresses all of its
## effects, Transform included).
## 2026-12-09 batch 4 (Domain Tesseract): a Power on the Field may have a Transform too, and a card may have several
## versions to transform into (CardDB.transform_targets; transform_choices says which are open now). A Unit's
## transformation is a Summon, so a Domain Tesseract - Type's Water line that stops its controller Summoning stops it too.
func can_transform(uid: int) -> bool:
	if not cards.has(uid) or not (cards[uid]["zone"] in ["unit", "power"]) or not is_face_up(uid) or is_debilitated(uid):
		return false
	if CardDB.transform_targets(int(cards[uid]["id"])).is_empty():
		return false
	if cards[uid]["zone"] == "unit" and domain_summon_locked(int(cards[uid]["ctl"])):
		return false
	return true


## 2026-12-09 batch 4: the cards field card `uid` may transform into now: its target, or each of its options (a card
## with several picks one). (The Domain Tesseract versions that used to be gated here were deleted on 10 Dec 2026 b.)
func transform_choices(uid: int) -> Array[int]:
	var out: Array[int] = []
	if not cards.has(uid):
		return out
	for t in CardDB.transform_targets(int(cards[uid]["id"])):
		out.append(t)
	return out


## L23: replaces unit `uid`'s card with the card it transforms into, for the rest of THIS game (the
## instance keeps the new card wherever it goes: Spent, Hand, Draw, Exhaust...; the next game of a
## series starts from the series deck, which keeps the base card). 2026-11-10 (owner): a transformation is
## a Summon; the caller follows this with SpecialOps.summon_tail (On Summon, then the summon-response
## window). State carries over (confirmed rule, re-confirmed 2026-11-10): zone, slot and stance; statuses,
## Runes, counters and every temporary or permanent stat and cost change. Base ATK/DEF and the
## printed cost become the new card's, so a copied base (base_atk/base_def) and a copied art go;
## once-per-turn uses belong to the old card's abilities and are cleared.
## 2026-12-09 batch 4: `to_id` picks the version of a card with several (a Domain Tesseract base); -1 takes its one
## target. The same replacement transforms a Power (no stats, so only the card, its once-per-turn uses and marks).
func transform_unit(uid: int, to_id: int = -1) -> void:
	var inst: Dictionary = cards[uid]
	var from_id: int = int(inst["id"])
	if to_id == -1:
		to_id = CardDB.transforms_into(from_id)
	if to_id == -1 or not (to_id in CardDB.transform_targets(from_id)):
		return
	var from_name := name_of(uid)
	inst["id"] = to_id
	inst["transformed_turn"] = turn          # its new form's start-of-turn effects first fire next turn
	inst["base_atk"] = null
	inst["base_def"] = null
	inst["art_o"] = null
	inst["opt"] = {}
	inst["marks"] = {}                   # 2026-11-17: its new form starts without the old one's marks
	add_log("%s transforms %s into %s." % [pname(int(inst["ctl"])), from_name, name_of(uid)])
	var at := fx_pos(uid)                    # b #16 (owner, 10 Dec 2026): the set piece on any Field zone, Powers too
	if not at.is_empty():
		add_fx({"k": "transform", "at": at, "from": from_id, "to": to_id})
	note("transform", {"uid": uid, "p": int(inst["ctl"]), "from": from_id, "to": to_id})


## True while Sneaky Snunday reverses ATK/DEF gains and losses this turn (an even number of copies cancels).
func reversal_active() -> bool:
	return reversal_turn == turn and reversal_count % 2 == 1


## True while Freaky Funday switches ATK and DEF in card effects this turn.
func swap_active() -> bool:
	return swap_turn == turn and swap_count % 2 == 1


## Returns {"atk", "def", "parts": [explanations]} for a unit, recalculated live. A unit switched
## by Freaky Funday shows base + earlier modifiers switched; modifiers applied since were switched
## when applied and auras are switched while Funday lasts, so they are added as they are.
## L15 (owner, 2026-11-05) Sneaky Snunday: "Until the end of this turn: all new and ongoing ATK/DEF
## gains and losses are reversed." While it is active a unit on the Field reads
## base - (unreversed - base): the whole difference from its base is mirrored, permanent changes from
## earlier turns included. The reference base is the one Freaky Funday shows (switched when the unit
## is switched); the unreversed value is the raw sum, so a loss past zero is mirrored in full; the
## floor at 0 applies to the result. A unit that cannot gain ATK/DEF (no_gain) is never raised above
## that base by the mirror either.
## `items` (an Array, or null; owner, 14 Dec 2026, #25): when given, each line of "parts" after the Base one is also
## appended to it as a Dictionary, for the details pane to merge and explain: a change {"src", "id" (the source
## card's id, -1 when unknown), "fx" (its effect: a trigger, an ability or an aura), "how" (MatchEngine.stat_mod_origin;
## "aura" for an aura), "atk", "def", "span" (" (this turn)", " (permanent)" or "")}, any other line {"line": text}.
func stat_breakdown(uid: int, items: Variant = null) -> Dictionary:
	var inst: Dictionary = cards[uid]
	var atk := base_atk(uid)
	var def := base_def(uid)
	var parts := ["Base %d/%d" % [atk, def]]
	var ref_atk := atk
	var ref_def := def
	var no_gain := has_flag(uid, "no_gain")
	var sw: bool = swapped.has(uid) and inst["zone"] == "unit"
	var later_atk := 0
	var later_def := 0
	var later_parts := []
	var later_items := []
	for m in inst["mods"]:
		var ma: int = m["atk"]
		var md: int = m["def"]
		if no_gain:
			ma = mini(ma, 0)
			md = mini(md, 0)
		var span := " (this turn)" if m["until"] == "turn" else (" (permanent)" if m["until"] == "game" else "")
		var part := "%s %+d/%+d%s" % [m.get("src", "effect"), ma, md, span]
		var item := {"src": String(m.get("src", "effect")), "id": int(m.get("id", -1)), "fx": String(m.get("fx", "")),
			"how": String(m.get("how", "")), "atk": ma, "def": md, "span": span} if items != null else {}
		if sw and not m.get("pre_swap", false):
			later_atk += ma
			later_def += md
			if ma != 0 or md != 0:
				later_parts.append(part)
				later_items.append(item)
			continue
		atk += ma
		def += md
		if ma != 0 or md != 0:
			parts.append(part)
			if items != null:
				items.append(item)
	if sw:
		var t := atk
		atk = def
		def = t
		ref_atk = base_def(uid)
		ref_def = base_atk(uid)
		parts.append("Freaky Funday: ATK/DEF switched")
		if items != null:
			items.append({"line": parts[-1]})
	atk += later_atk
	def += later_def
	parts += later_parts
	if items != null:
		items.append_array(later_items)
	if inst["zone"] == "unit":
		for aura in CardScripts.auras_for(self, uid):
			var aa: int = aura["atk"]
			var ad: int = aura["def"]
			if swap_active():
				var ta := aa
				aa = ad
				ad = ta
			if no_gain:
				aa = mini(aa, 0)
				ad = mini(ad, 0)
			atk += aa
			def += ad
			if aa != 0 or ad != 0:
				parts.append("%s %+d/%+d" % [aura["src"], aa, ad])
				if items != null:
					items.append({"src": String(aura["src"]), "id": int(aura.get("id", -1)), "fx": String(aura.get("fx", "aura")),
						"how": "aura", "atk": aa, "def": ad, "span": ""})
		if reversal_active():
			var da := atk - ref_atk
			var dd := def - ref_def
			if da != 0 or dd != 0:
				atk = ref_atk - da
				def = ref_def - dd
				if no_gain:
					atk = mini(atk, ref_atk)
					def = mini(def, ref_def)
				parts.append("Sneaky Snunday: %+d/%+d reversed to %+d/%+d" % [da, dd, atk - ref_atk, def - ref_def])
				if items != null:
					items.append({"line": parts[-1]})
	return {"atk": maxi(atk, 0), "def": maxi(def, 0), "parts": parts}


## Current ATK of unit uid.
func atk_of(uid: int) -> int:
	return stat_breakdown(uid)["atk"]


## Current DEF of unit uid.
func def_of(uid: int) -> int:
	return stat_breakdown(uid)["def"]


## Snow Tiger Paladin (190): player p's "until the start of your next turn" effects.
const TFX_TRAPS_COST_LESS := "traps_cost_less"
const TFX_TRAPS_INDESTRUCTIBLE := "traps_indestructible"


## Snow Tiger Paladin (190, continuous since 2026-11-10): true while one of player p's undebilitated
## Snow Tiger Paladins is "protecting" (a unit behind it: Traps cost 1 AP less) or "protected"
## (a unit in front of it: Traps cannot be Destroyed).
func snow_tiger_active(p: int, how: String) -> bool:
	for u in field_units(p):
		if has_flag(u, "snow_tiger"):
			if how == "protecting" and protected_by(u) != -1:
				return true
			if how == "protected" and is_protected(u):
				return true
	return false


## Starts player p's effect `effect` now; it lasts until the start of p's next turn.
func start_turn_effect(p: int, effect: String) -> void:
	if not players[p].has("turn_fx"):
		players[p]["turn_fx"] = {}
	players[p]["turn_fx"][effect] = turn


## True while player p's effect `effect` lasts: from the turn it was applied until the start of
## p's next turn (turns alternate, so two turns later).
func turn_effect_active(p: int, effect: String) -> bool:
	var t: int = int(players[p].get("turn_fx", {}).get(effect, -1))
	return t != -1 and turn >= t and turn < t + 2


## Whether a short cost change `m` ({"n", "turn", "until"} in a card's "cost_t") applies now: from its turn
## through `until` (SpecialOps._op_cost_turn; entries without `until` last their own turn only).
func cost_t_live(m: Dictionary) -> bool:
	var t := int(m["turn"])
	return turn >= t and turn <= int(m.get("until", t))


## Current ordinary AP cost (floored at zero). Extra-deck cards return -1 (no ordinary cost).
## `why` (an Array, or null): when given, each change is appended to it as a line naming its source (cost_parts).
func current_cost(uid: int, why: Variant = null) -> int:
	var df := d(uid)
	if df["cost_kind"] != "ap":
		return -1
	# A card with no printed cost (2026-12-09: a Domain Tesseract version, only ever transformed into) costs nothing.
	if df["cost"] == null:
		return 0
	var inst: Dictionary = cards[uid]
	var v: int = int(df["cost"]) + _own_cost_changes(uid, why)
	var p: int = inst["owner"]
	var all_t := hand_cost_turn(uid)
	v += all_t
	if why != null and all_t != 0:
		for m in players[p].get("cost_all_t", []):
			if int(m["turn"]) == turn:
				_cost_why(why, String(m.get("src", "Effect")), int(m["n"]), " (this turn)", "ap")
	var cat: String = df["category"]
	if cat == "spell" and player_has_flag(p, "spells_cost_less"):
		v -= 1
		_cost_why(why, _flag_source(p, "spells_cost_less"), -1, "", "ap")
	if cat == "trap" and player_has_flag(p, "traps_cost_less"):
		v -= 1
		_cost_why(why, _flag_source(p, "traps_cost_less"), -1, "", "ap")
	if cat == "trap" and snow_tiger_active(p, "protecting"):
		v -= 1                            # Snow Tiger Paladin, Protecting a Unit (stacks with the Guild)
		_cost_why(why, _flag_source(p, "snow_tiger", true), -1, "", "ap")
	# Reinforcements: -1 AP (2026-11-03; it was -2). 2026-11-16 (owner): only the cards in its controller's Hand
	# ("should not affect cards not in hand"). 2026-12-03 sheet: "If you have no Units: your Units in Hand cost
	# -1 AP" (was: while only the opponent controlled a unit; the opponent's Field no longer matters).
	if CardDB.is_unit_category(cat) and inst["zone"] == "hand" and player_has_flag(p, "units_cost_less_if_behind") \
			and field_units(p).is_empty():
		v -= 1
		_cost_why(why, _flag_source(p, "units_cost_less_if_behind"), -1, "", "ap")
	# The Old Way (210; copies do not stack, as the other cost Powers). 2026-12-03 sheet: "Your 2 and 3 Cost Units
	# cost -1 AP" (old_way_applies). Tiger Mage (223): your Powers cost 1 AP less while it is Protecting a Unit.
	if old_way_applies(uid):
		v -= 1
		_cost_why(why, _flag_source(p, "old_way"), -1, "", "ap")
	if cat == "power" and tiger_mage_active(p, "protecting"):
		v -= 1
		_cost_why(why, _flag_source(p, "tiger_mage", true), -1, "", "ap")
	return maxi(v, 0)


## Owner, 11 Dec 2026 ("like with atk/def modifications we list the source in the details pane, we should do the
## same for cost modifications"): the changes to card `uid`'s current cost (AP, Arcane or Spirit), one line each
## naming its source in the stat_breakdown style: "Magical Council -1 AP", "Tyde, Councillor of The Order -1 AP
## (this turn)", "Street Venom +1 AP (permanent)". Empty when nothing changes it (and for a Fusion).
func cost_parts(uid: int) -> Array:
	var why := []
	if d(uid)["cost_kind"] == "ap":
		current_cost(uid, why)
	elif d(uid)["cost_kind"] in ["arcane", "spirit"] and d(uid)["cost"] != null:
		_own_cost_changes(uid, why)
	return why


## Card `uid`'s own cost changes (cost_p, the live cost_t entries), listed in `why` (Array or null) by source.
func _own_cost_changes(uid: int, why: Variant) -> int:
	var inst: Dictionary = cards[uid]
	var kind := String(d(uid)["cost_kind"])
	var v: int = inst["cost_p"]
	if why != null and v != 0:
		# By source, in the order they first applied; whatever no source accounts for (a change made before
		# sources were kept, a simulation reset) reads as "Effect".
		var by_src := {}
		var left := v
		for e in inst.get("cost_p_src", []):
			by_src[String(e["src"])] = int(by_src.get(String(e["src"]), 0)) + int(e["n"])
			left -= int(e["n"])
		if left != 0:
			by_src["Effect"] = int(by_src.get("Effect", 0)) + left
		for k in by_src:
			_cost_why(why, k, int(by_src[k]), " (permanent)", kind)
	for m in inst["cost_t"]:
		if cost_t_live(m):
			v += m["n"]
			if why != null:
				_cost_why(why, String(m.get("src", "Effect")), int(m["n"]), " (this turn)" if int(m.get("until", m["turn"])) == turn else " (until your next turn ends)", kind)
	return v


## Appends "<src> <n>[ AP]<span>" to `why` (an Array; nothing when null or `n` is 0).
func _cost_why(why: Variant, src: String, n: int, span: String, kind: String) -> void:
	if why == null or n == 0:
		return
	(why as Array).append("%s %+d%s%s" % [src, n, " AP" if kind == "ap" else "", span])


## The name of player p's card giving the cost flag `flag` (a Power or a Unit on the Field; `protecting`: a Unit
## with it that is Protecting another, Snow Tiger Paladin / Tiger Mage), or "Effect" when none is found.
func _flag_source(p: int, flag: String, protecting: bool = false) -> String:
	for u in field_units(p) + power_cards(p):
		if has_flag(u, flag) and (not protecting or protected_by(u) != -1):
			return name_of(u)
	return "Effect"


## 2026-12-02 (owner: Obsessive Gratification "should make all your cards cheaper not just in your hand"): the
## player-wide cost change of this turn that applies to AP card `uid`. It applies to every card its owner has in
## Hand while that turn lasts, so cards drawn or searched later in the turn are cheaper too. Every AP cost a card
## is played with (summon, set, cast, Power) is paid from the Hand (MatchEngine._op_pay); Extra Deck units have
## Arcane / Spirit / Fusion costs, not AP, so they are not affected. Floored with the rest in current_cost.
func hand_cost_turn(uid: int) -> int:
	var inst: Dictionary = cards[uid]
	if inst["zone"] != "hand":
		return 0
	var v := 0
	for m in players[int(inst["owner"])].get("cost_all_t", []):
		if int(m["turn"]) == turn:
			v += int(m["n"])
	return v


## Current Arcane (Runes needed) or Spirit (exact Spent total) cost: the printed cost plus the
## card's permanent and this-turn cost changes, floored at zero. Owner rule 2026-10-18: cards that
## raise another card's cost (Shimmer Serum) raise these costs too. null for a "?" Arcane cost
## (any number of Runes); -1 for every other kind of card.
func extra_cost(uid: int) -> Variant:
	var df := d(uid)
	if not (df["cost_kind"] in ["arcane", "spirit"]):
		return -1
	if df["cost"] == null:
		return null
	return maxi(int(df["cost"]) + _own_cost_changes(uid, null), 0)


## Printed cost label using the current cost where it applies.
func cost_text(uid: int) -> String:
	var kind: String = d(uid)["cost_kind"]
	if kind == "ap" and d(uid)["cost"] == null:
		return ""   # no printed cost, no label (a Domain Tesseract version)
	return CardDB.cost_label(d(uid), extra_cost(uid) if kind in ["arcane", "spirit"] else current_cost(uid))


# ---------------------------------------------------------------- statuses

## True if uid has any buff.
func has_any_buff(uid: int) -> bool:
	for s in cards[uid]["st"]:
		if CardDB.is_buff(s) and cards[uid]["st"][s] > 0:
			return true
	return false


## True if uid has any debuff.
func has_any_debuff(uid: int) -> bool:
	for s in cards[uid]["st"]:
		if CardDB.is_debuff(s) and cards[uid]["st"][s] > 0:
			return true
	return false


## Stacks of status s on uid.
func status_count(uid: int, s: String) -> int:
	if s == "rune":
		return cards[uid]["runes"]
	return cards[uid]["st"].get(s, 0)


func _set_status(uid: int, s: String, n: int) -> void:
	if s == "rune":
		cards[uid]["runes"] = maxi(n, 0)
		return
	if n <= 0:
		cards[uid]["st"].erase(s)
	else:
		cards[uid]["st"][s] = n


func _clear_statuses_of_class(uid: int, buffs: bool) -> Array:
	var removed := []
	for s in cards[uid]["st"].keys():
		if (buffs and CardDB.is_buff(s)) or (not buffs and CardDB.is_debuff(s)):
			removed.append(s)
			cards[uid]["st"].erase(s)
	return removed


## Applies n stacks of a status, honouring Curse/Cleanse prevention and Cleanse
## clearing. Runes are counters and bypass both. Returns the stacks actually added.
## Curse prevents a Buff (Cleanse included) and Cleanse prevents a Debuff (Curse included).
## L20 (owner, 2026-11-05): `batch` groups the applications of one effect resolution ("at the same
## time"; EffectEngine.status_batch). The first application a stack prevents on a unit consumes one
## stack; every later Buff (for Curse) or Debuff (for Cleanse) of the same batch on that unit is
## prevented too without consuming another. Each unit is independent. Without a batch every
## application stands alone. Each prevention emits the presentation event
## {"k": "status_blocked", "at": fx_pos, "s": prevented status, "n": stacks, "by": "cleanse" | "curse",
## "used": whether this one consumed the stack}.
func apply_status(uid: int, s: String, n: int, batch: Dictionary = {}) -> int:
	if n <= 0 or not cards.has(uid):
		return 0
	if s == "eternal":
		mark(uid, "eternal_applied")      # 2026-11-17 (The Sweeper: "has had Eternal applied")
	if s == "rune":
		_set_status(uid, "rune", status_count(uid, "rune") + n)
		card_log(uid, "§ gains %d Rune (now %d)." % [n, status_count(uid, "rune")])
		var rpos := fx_pos(uid)
		if not rpos.is_empty():
			add_fx({"k": "status", "at": rpos, "s": "rune", "n": n})
		return n
	if CardDB.is_buff(s) and has_flag(uid, "no_buffs"):
		card_log(uid, "§ cannot receive Buffs.")
		return 0
	var by := ""
	if CardDB.is_buff(s) and (status_count(uid, "curse") > 0 or _batch_blocked(batch, "curse", uid)):
		by = "curse"
	elif CardDB.is_debuff(s) and (status_count(uid, "cleanse") > 0 or _batch_blocked(batch, "cleanse", uid)):
		by = "cleanse"
	if by != "":
		var used := not _batch_blocked(batch, by, uid)
		if used:
			_set_status(uid, by, status_count(uid, by) - 1)
			if not batch.has(by):
				batch[by] = {}
			batch[by][uid] = true
			card_log(uid, "%s on § prevents %s (%s -1)." % [CardDB.status_name(by), CardDB.status_name(s), CardDB.status_name(by)])
		else:
			card_log(uid, "%s on § also prevents %s (applied at the same time)." % [CardDB.status_name(by), CardDB.status_name(s)])
		var bpos := fx_pos(uid)
		if not bpos.is_empty():
			add_fx({"k": "status_blocked", "at": bpos, "s": s, "n": n, "by": by, "used": used})
			if used and status_count(uid, by) <= 0:
				status_fx(uid, "status_expire", by)   # QA final: the ward's last stack is gone
		return 0
	_set_status(uid, s, status_count(uid, s) + n)
	card_log(uid, "§ gains %d %s (now %d)." % [n, CardDB.status_name(s), status_count(uid, s)])
	var pos := fx_pos(uid)
	if not pos.is_empty():
		add_fx({"k": "status", "at": pos, "s": s, "n": n})
	_after_status_gain(uid, s)
	return n


## L20: true when a `by` ("cleanse" / "curse") stack already prevented an application on unit `uid`
## within `batch`.
static func _batch_blocked(batch: Dictionary, by: String, uid: int) -> bool:
	return batch.has(by) and (batch[by] as Dictionary).has(uid)


## Cleanse clears all existing debuffs when gained (consuming one stack);
## Curse clears all existing buffs when gained (consuming one stack).
## QA final: each cleared status, and the Cleanse / Curse stack when its last one is spent, emits
## "status_expire" (L8), so no badge vanishes without its fade.
func _after_status_gain(uid: int, s: String) -> void:
	if s == "cleanse" and has_any_debuff(uid):
		var removed := _clear_statuses_of_class(uid, false)
		card_log(uid, "Cleanse removes %s from § (Cleanse -1)." % ", ".join(removed.map(func(r): return CardDB.status_name(r))))
		for r in removed:
			status_fx(uid, "status_expire", r)
		decrement_status(uid, "cleanse")
	elif s == "curse" and has_any_buff(uid):
		var removed := _clear_statuses_of_class(uid, true)
		card_log(uid, "Curse removes %s from § (Curse -1)." % ", ".join(removed.map(func(r): return CardDB.status_name(r))))
		for r in removed:
			status_fx(uid, "status_expire", r)
		decrement_status(uid, "curse")


## Persistent (this game) cost change; floored so the card's cost never goes below zero.
## `private_log`: the card is hidden from the opponent (a set card destroyed face down), so only
## its owner reads which card it was. 2026-12-02 (owner: "Heretic also tells the opponent what card I
## selected"): the line is private too whenever the card is not public now (a card in Hand made cheaper by
## Tyde 172, Leah 224 or Heretic 201; a card in a pile).
## `src`: the name of the card that made the change (kept in the card's "cost_p_src" for cost_parts).
func change_cost_perm(uid: int, n: int, private_log: bool = false, src: String = "Effect") -> void:
	private_log = private_log or not is_public_card(uid)
	var df := d(uid)
	var printed: int = df["cost"] if df["cost"] != null else 0
	var before: int = cards[uid]["cost_p"]
	cards[uid]["cost_p"] = maxi(before + n, -printed)
	if cards[uid]["cost_p"] != before:
		cards[uid].get_or_add("cost_p_src", []).append({"n": cards[uid]["cost_p"] - before, "src": src})
	var text := "%s cost changes by %+d for the rest of this game (now %d)." % [possessive(name_of(uid)), cards[uid]["cost_p"] - before, maxi(printed + cards[uid]["cost_p"], 0)]
	if private_log:
		add_log("", {cards[uid]["owner"]: text})
	else:
		add_log(text)


## Removes n stacks of status s from uid. L8: a status that wears off a card on the Field emits the
## presentation event {"k": "status_expire", "at": fx_pos, "s": s}.
## 2026-11-17: a game-long mark on card `uid` (cleared when it transforms), read by the "self_mark" condition.
## 2026-12-09 (owner, every Transform: "if they leave the field they should need to meet the condition again, not
## allow transform straight away on resummon"): a mark is a state of the card on the Field. It is only set on a card
## that is on the Field (a Komodo destroyed in the same battle as its victim gets none) and _reset_field_state
## clears it when the card leaves.
func mark(uid: int, name: String) -> void:
	if on_field(uid):
		if not cards[uid].has("marks"):
			cards[uid]["marks"] = {}
		cards[uid]["marks"][name] = true


func decrement_status(uid: int, s: String, n: int = 1) -> void:
	var before := status_count(uid, s)
	_set_status(uid, s, before - n)
	if before > 0 and status_count(uid, s) <= 0:
		status_fx(uid, "status_expire", s)


## L8: a presentation event about status `s` on card `uid` ("status_tick" / "status_expire"), when the
## card is on the Field (field statuses are public). `n` > 0 adds the amount (a tick's Damage / Heal).
func status_fx(uid: int, k: String, s: String, n: int = 0) -> void:
	var pos := fx_pos(uid)
	if pos.is_empty():
		return
	var ev := {"k": k, "at": pos, "s": s}
	if n > 0:
		ev["n"] = n
	add_fx(ev)


# ---------------------------------------------------------------- HP and AP

## Changes HP: a negative amount is Damage taken, a positive one is Healing (2026-10-18 wording).
## Returns true if the game ended. Immediate defeat at zero.
## Owner, 10 Dec 2026 (b) #12: Healing never takes HP above the player's maximum (max_hp_of): it heals only what is
## missing, and nothing at full HP. Every Heal of a match (card effects, Medic, Vitality...) comes through here.
func change_hp(p: int, amount: int, reason: String) -> bool:
	if amount == 0 or winner != -1:
		return winner != -1
	if amount > 0:
		amount = mini(amount, maxi(max_hp_of(p) - int(players[p]["hp"]), 0))
		if amount == 0:
			add_log("%s is at full HP%s." % [pname(p), reason])
			return false
	players[p]["hp"] += amount
	if amount < 0:
		add_log("%s takes %d Damage%s (HP %d)." % [pname(p), -amount, reason, players[p]["hp"]])
	else:
		add_log("%s heals %d HP%s (HP %d)." % [pname(p), amount, reason, players[p]["hp"]])
	add_fx({"k": "hp", "p": p, "d": amount})
	note("hp", {"p": p, "d": amount})
	if players[p]["hp"] <= 0:
		players[p]["hp"] = 0
		end_game(opp(p), "%s reached 0 HP" % pname(p))
		return true
	return false


## Player p's maximum HP in this game (`max_hp`; START_HP for a player made before it existed).
func max_hp_of(p: int) -> int:
	return int(players[p].get("max_hp", START_HP))


## Ends the game with winner win for the given reason.
func end_game(win: int, reason: String) -> void:
	if winner != -1:
		return
	winner = win
	phase = PHASE_OVER
	note("game_over", {"winner": win, "reason": reason})
	add_log("GAME OVER: %s wins" % pname(win))   # D7: no reason in the log; the event keeps it (m4: sentence case)
	add_fx({"k": "game_over", "winner": win})
	_on_game_over()


func _on_game_over() -> void:
	pass


## Changes player p's AP by amount and logs the reason.
func change_ap(p: int, amount: int, reason: String) -> void:
	if amount == 0:
		return
	players[p]["ap"] = maxi(players[p]["ap"] + amount, 0)
	players[p]["ap_peak"] = maxi(players[p].get("ap_peak", 0), players[p]["ap"])
	add_log("%s %s %d AP%s (AP %d)." % [pname(p), "gains" if amount > 0 else "loses", absi(amount), reason, players[p]["ap"]])
	add_fx({"k": "ap", "p": p, "d": amount})


# ---------------------------------------------------------------- zone movement

func _remove_from_zone(uid: int) -> void:
	var inst: Dictionary = cards[uid]
	var p: int = inst["ctl"] if inst["zone"] in ["unit", "backrow", "power"] else inst["owner"]
	match inst["zone"]:
		"unit":
			players[p]["units"][inst["slot"]] = -1
		"backrow":
			players[p]["backrow"][inst["slot"]] = -1
		"power":
			players[p]["powers"][inst["slot"]] = -1
		"hand", "draw", "spent", "exhaust", "extra":
			if inst["zone"] == "hand":
				note("hand_exit", {"uid": uid})
				# Owner, 10 Dec 2026: "Retain should not persist once you play a card to the field". A status on a
				# Hand card (Retain is the only one) belongs to it in the Hand: it is gone once the card leaves
				# (summoned, set, played as a Power, cast, discarded), so it does not come back with the card.
				inst["st"] = {}
			players[inst["owner"]][inst["zone"]].erase(uid)
	inst["slot"] = -1


## Resets field-only state when a card leaves Field. Persistent cost changes survive.
## 2026-12-03 (owner): an ATK/DEF change with no stated duration lasts while the card is on the Field (cleared
## here); one that says "permanently" lasts for the rest of this Duel (`until` "game", e.g. Shen 21, Solomon,
## the Tyrannical 181) and survives leaving the Field and coming back.
func _reset_field_state(uid: int) -> void:
	var inst: Dictionary = cards[uid]
	swapped.erase(uid)                 # back on the Field later it is a new card
	inst["st"] = {}
	inst["runes"] = 0
	inst["mods"] = inst["mods"].filter(func(m): return String(m.get("until", "")) == "game")
	inst["opt"] = {}
	inst["type_o"] = null
	inst["race_o"] = null
	inst["base_atk"] = null
	inst["base_def"] = null
	inst["art_o"] = null               # L11: a copied unit's art lasts only while on the Field
	inst["stance"] = "atk"
	inst["face_up"] = false
	inst.erase("revealed")              # #9 (10 Dec 2026 b): Revealed lasts while the card is on the Field
	inst["ctl"] = inst["owner"]
	inst["control_until"] = -1
	inst.erase("control_slot")
	inst.erase("runes_used")
	inst.erase("glass_race")            # Mirror of Metamorphosis (212): its Race lasts while it is on the Field
	inst.erase("glass_at")
	inst.erase("lantern_t")             # FB-15: a Tyrant's Lantern's effect ends when the unit leaves the Field
	inst["marks"] = {}                  # 2026-12-09 (owner): a met Transform condition is not kept off the Field (mark)
	# Mirrorflesh / Ultimate Dragon read the Units Tributed for *this* Fusion Summon only.
	inst.erase("fusion_mats")


## Card upgrades (owner's CSV, 11 Dec 2026; data/card_upgrades.json): true while card `uid` carries upgrade `key` and
## has not used it this game (each fires once per game, the first time).
func upgrade_ready(uid: int, key: String) -> bool:
	if not cards.has(uid):
		return false
	var inst: Dictionary = cards[uid]
	return key in inst.get("upgrades", []) and not (key in inst.get("upgrades_used", []))


## Marks upgrade `key` of card `uid` used (its seal dims until the next game) and logs it for player `p`: "<card>'s
## <Upgrade> upgrade fires." with an "upgrade" fx ({k, key, p, id, at}). `public` false (a card in a hidden pile, or a
## face-down set card): only its owner reads its name and sees its identity in the fx.
func upgrade_fire(uid: int, key: String, p: int, public: bool = true) -> void:
	var inst: Dictionary = cards[uid]
	if not (key in inst["upgrades_used"]):
		inst["upgrades_used"].append(key)
	var label := CardUpgrades.display_name(key)
	var line := "%s %s upgrade fires." % [possessive(name_of(uid)), label]
	if public:
		add_log(line)
		add_fx({"k": "upgrade", "key": key, "p": p, "id": d(uid)["id"], "at": fx_pos(uid)})
	else:
		var owner: int = int(inst["owner"])
		add_log("A card's %s upgrade fires." % label, {owner: line})
		var fx := {"k": "upgrade", "key": key, "p": p, "at": fx_pos(uid)}
		fx.merge(fx_identity(uid, [owner]))
		add_fx(fx)
	note("upgrade", {"uid": uid, "p": p, "key": key})


## Moves a card to a pile ("hand", "draw", "draw_top", "spent", "exhaust", "extra").
## Extra-deck cards sent to Hand/Draw go back to the Extra Deck instead (P-17 style).
func move_to_pile(uid: int, dest: String) -> void:
	var inst: Dictionary = cards[uid]
	var was_field := on_field(uid)
	var from_zone: String = inst["zone"]
	var was_public := is_public_card(uid)     # Dimension Traveller's log line names only a card everyone saw
	if inst["zone"] == "hand" and dest != "hand":
		inst["st"] = {}
	# Street Venom (182, 2026-12-03 sheet): "If this Spell leaves the Field: this Spell permanently costs +1 AP"
	# (was: each time it was activated). Any departure from the Field counts: used (from a set zone, or a cast
	# Spell resolving in limbo), negated or destroyed. (Energy Dispel's old "sent from Field to Spent: +1 AP",
	# the former `cost_up_on_spent`, is gone: it is Exhausted instead.)
	if (was_field or from_zone == "limbo") and dest != "limbo" and CardScripts.get_entry(inst["id"]).get("flags", []).has("cost_up_on_leave"):
		change_cost_perm(uid, 1, inst["zone"] == "backrow" and not is_face_up(uid), name_of(uid))
	if was_field and inst["zone"] == "unit":
		inst["orig_slot"] = inst["slot"]
	# Domain Tesseract - Type, DARK: read before the card leaves (it is the departure that counts).
	var leaves := (was_field or from_zone == "limbo") and dest != "limbo"
	var leave_dmg := domain_leave_damage(uid) if leaves else 0
	# Instant Gratification (228, 2026-12-10 sheet): "If this Spell leaves the Field: you take -10 HP Damage" (its
	# controller; `leave_hp` in the card's script entry). Used, negated or destroyed alike, as Street Venom above.
	var leave_hp: int = int(CardScripts.get_entry(int(inst["id"])).get("leave_hp", 0)) if leaves else 0
	var leaver_ctl: int = int(inst["ctl"])
	var leaver_label := public_label(uid) if leave_dmg > 0 else ""
	_remove_from_zone(uid)
	if was_field:
		_reset_field_state(uid)
	var owner: int = inst["owner"]
	if dest in ["hand", "draw", "draw_top"] and is_extra(uid):
		dest = "extra"
	# Dimension Traveller (owner's CSV, 11 Dec 2026): "First time this card is Exhausted, move it to the bottom of Spent."
	var traveller := dest == "exhaust" and upgrade_ready(uid, CardUpgrades.DIMENSION_TRAVELLER)
	if traveller:
		dest = "spent_bottom"
	match dest:
		"spent_bottom":
			players[owner]["spent"].insert(0, uid)   # the top of Spent is the end of the array
			inst["zone"] = "spent"
		"draw_top":
			players[owner]["draw"].append(uid)  # top of Draw = end of array
			inst["zone"] = "draw"
		"draw":
			var pos := rng.randi_range(0, players[owner]["draw"].size())
			players[owner]["draw"].insert(pos, uid)
			inst["zone"] = "draw"
		_:
			players[owner][dest].append(uid)
			inst["zone"] = dest
	if dest == "hand" and from_zone != "hand":
		note("to_hand", {"uid": uid, "from": from_zone})
	inst["face_up"] = false
	inst["slot"] = -1
	if traveller:
		upgrade_fire(uid, CardUpgrades.DIMENSION_TRAVELLER, owner, was_public)
	if leave_dmg > 0:
		change_hp(leaver_ctl, -leave_dmg, " (%s left the Field: Domain Tesseract - Dark)" % leaver_label)
	if leave_hp != 0:
		change_hp(leaver_ctl, leave_hp, " (%s left the Field)" % name_of(uid))


## Puts unit uid in slot for player p with the given stance.
func place_unit(uid: int, p: int, slot: int, stance: String) -> void:
	_remove_from_zone(uid)
	var inst: Dictionary = cards[uid]
	inst["zone"] = "unit"
	inst["slot"] = slot
	inst["ctl"] = p
	inst["stance"] = stance
	inst["face_up"] = true
	inst["summoned_turn"] = turn
	# B3 (owner feedback 2026-10-20): a unit summoned in its controller's Recovery Phase may still
	# change stance in that phase (it entered in Attack stance without a choice).
	inst["summoned_phase"] = phase
	players[p]["units"][slot] = uid


## Moves unit uid to another slot.
func move_unit_slot(uid: int, slot: int) -> void:
	var inst: Dictionary = cards[uid]
	players[inst["ctl"]]["units"][inst["slot"]] = -1
	players[inst["ctl"]]["units"][slot] = uid
	inst["slot"] = slot


## Shuffles arr in place with the game rng.
func shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


## Draws up to n cards; recycles Spent when Draw is empty. Missing draws are skipped.
func draw_cards(p: int, n: int) -> Array:
	var drawn := []
	for i in range(n):
		if players[p]["draw"].is_empty():
			recycle_spent(p)
		if players[p]["draw"].is_empty():
			# C-04 (user): each draw that cannot be made costs fatigue HP (configurable).
			var missing := n - i
			var per: int = int(config.get("fatigue_damage", 2))
			add_log("%s has no cards to draw (%d draw%s missed)." % [pname(p), missing, "" if missing == 1 else "s"])
			if per > 0:
				change_hp(p, -per * missing, " (fatigue)")
			break
		var uid: int = players[p]["draw"].pop_back()
		cards[uid]["zone"] = "hand"
		players[p]["hand"].append(uid)
		drawn.append(uid)
		note("draw", {"p": p, "uid": uid})
	if not drawn.is_empty():
		var names := ", ".join(drawn.map(func(u): return name_of(u)))
		add_log("%s draws %d card%s." % [pname(p), drawn.size(), "" if drawn.size() == 1 else "s"],
			{p: "You draw %d: %s." % [drawn.size(), names]})
		add_fx({"k": "draw", "p": p, "n": drawn.size()})
	return drawn


## Shuffles Spent into Draw; Fusion/Arcane/Spirit cards return to the Extra Deck.
func recycle_spent(p: int) -> void:
	var spent: Array = players[p]["spent"].duplicate()
	if spent.is_empty():
		return
	var to_extra := 0
	for uid in spent:
		players[p]["spent"].erase(uid)
		if is_extra(uid):
			players[p]["extra"].append(uid)
			cards[uid]["zone"] = "extra"
			to_extra += 1
		else:
			players[p]["draw"].append(uid)
			cards[uid]["zone"] = "draw"
	shuffle_array(players[p]["draw"])
	add_log("%s recycles Spent: %d into Draw, %d to Extra Deck." % [pname(p), spent.size() - to_extra, to_extra])
	add_fx({"k": "shuffle", "p": p})   # M batch: presentation only (the reshuffle sound)


# ---------------------------------------------------------------- 2026-11-24 new cards (design: data/cards.json 210-231)

## The Old Way (210). 2026-12-03 sheet: "Your 2 and 3 Cost Units cost -1 AP" while it is on the Field (the old
## "no Fusion, Arcane or Spirit Units in your Extra Deck" condition became an activation restriction,
## power_play_blocked). True when AP card `uid` is a Unit in its owner's Hand whose printed Cost is 2 or 3 and its
## owner has a The Old Way on the Field. Only cards in Hand, as Reinforcements (owner, 2026-11-16: cost Powers
## "should not affect cards not in hand"); the printed Cost, so other reductions never move a card in or out.
func old_way_applies(uid: int) -> bool:
	var df := d(uid)
	var inst: Dictionary = cards[uid]
	if not CardDB.is_unit_category(String(df["category"])) or inst["zone"] != "hand" or df["cost_kind"] != "ap":
		return false
	if not (int(df["cost"]) in [2, 3]):
		return false
	return player_has_flag(int(inst["owner"]), "old_way")


## Why Power `uid` cannot be activated (played) by player p now, or "" when it can. Each is a card's own
## activation restriction, read wherever it is (a Power put into play from Spent obeys it too):
## The Old Way (210, 2026-12-03 sheet): "only if your Extra Deck does not contain cards"; and (2026-12-10) player p's
## Mark of Desire (149) forbids a 0 Cost one (zero_cost_lock_reason). Mark of Desire's own "only if your Deck does
## not contain a 0 Cost card" is gone (2026-12-10 sheet).
func power_play_blocked(uid: int, p: int) -> String:
	var flags: Array = CardScripts.get_entry(int(cards[uid]["id"])).get("flags", [])
	if flags.has("old_way") and not players[p]["extra"].is_empty():
		return "The Old Way can only be activated while your Extra Deck is empty."
	return zero_cost_lock_reason(p, uid)


## Mark of Desire (149, 2026-12-10 sheet), Ongoing "You cannot play 0 Cost cards.": why player p cannot play card
## `uid` (summon, cast, set or play it from Hand, or put a Power into play), or "". Only its controller is bound. The
## cost read is the current cost, the one the player would pay (cost changes included): a 1 Cost card made 0 by
## Obsessive Gratification is barred, a 0 Cost card made dearer is not. Fusion, Arcane and Spirit costs are not AP.
func zero_cost_lock_reason(p: int, uid: int) -> String:
	if d(uid)["cost_kind"] != "ap" or current_cost(uid) != 0:
		return ""
	for u in power_cards(p):
		if has_flag(u, "no_zero_cost_plays"):
			return "%s: You cannot play 0 Cost cards." % name_of(u)
	return ""


## Bahatia (141): true while an opposing undebilitated Bahatia of Type `t` stops player p summoning Units of that
## Type ("Your opponent cannot Summon Units with the same Type as this Unit").
func type_summon_locked(p: int, t: String) -> bool:
	if t == "":
		return false
	for u in field_units(opp(p)):
		if has_flag(u, "type_summon_lock") and unit_type(u) == t:
			return true
	return false


## 2026-12-10 (owner): why card `uid` in player p's Hand cannot be played because of an effect, or "" (the hand draws
## a blocked card with a steady red border, greyed, its cost gem still gold). Not AP, phase, free zones or targets:
## only a card or effect forbidding it. Bahatia (141) and Domain Tesseract - Type, Water line for a Unit's Summon; Domain
## Tesseract - Race (Mage / Warrior / Dragon lines) for Spells / Traps / Powers; Draw Virus for a Trap (it can only be
## Set); a Power's own restriction (The Old Way); Mark of Desire's 0 Cost rule for anything.
func effect_block_reason(p: int, uid: int) -> String:
	if not cards.has(uid) or int(cards[uid]["owner"]) != p or cards[uid]["zone"] != "hand":
		return ""
	var why := zero_cost_lock_reason(p, uid)
	if why != "":
		return why
	match String(d(uid)["category"]):
		"spell":
			return domain_lock_reason(p, "spells")
		"trap":
			why = domain_lock_reason(p, "traps")
			if why == "" and player_has_flag(opp(p), "no_set"):
				why = "Draw Virus: you cannot set cards."
			return why
		"power":
			why = domain_lock_reason(p, "powers")
			return why if why != "" else power_play_blocked(uid, p)
	if is_unit(uid) and not is_extra(uid):
		if type_summon_locked(p, unit_type(uid)):
			return "Your opponent's Bahatia prevents summoning %s units." % unit_type(uid)
		return domain_lock_reason(p, "summon")
	return ""


## Tiger Mage, Councillor of The Order (223): true while one of player p's undebilitated Tiger Mages is
## "protecting" (a unit behind it: p's Powers cost 1 AP less) or "protected" (a unit in front of it: p's Powers
## cannot be Destroyed). The Snow Tiger Paladin (190) pattern, for Powers.
func tiger_mage_active(p: int, how: String) -> bool:
	for u in field_units(p):
		if has_flag(u, "tiger_mage"):
			if how == "protecting" and protected_by(u) != -1:
				return true
			if how == "protected" and is_protected(u):
				return true
	return false


## Instant Gratification (228): true when player p cannot enter the Battle Phase this turn.
func battle_blocked(p: int) -> bool:
	return int(players[p].get("no_battle_turn", -1)) == turn


# ---------------------------------------------------------------- Domain Tesseract (236, 244)

## 2026-12-10 (b) (owner's "Changes (8)" sheet, design/card-database-update-2026-12-10b.md): Domain Tesseract - Type
## (236) and - Race (244) are single Powers with one Ongoing list: "If you have 2 or more Units of the following Types
## [Races] and only Units of that Type [Race], then the following Effect becomes active: ● WATER: ...". Their 13
## versions (237-243, 245-250) are deleted; each version's effect is a sub-effect (`domains` in the card's script entry,
## CardScripts.domain_sub) that is active while its condition holds for the Power's controller, read live (no
## transformation, nothing to revert). A sub-effect: {"key": "WATER", "type" or "race": X, "min": 2, plus what its
## effect needs: "locks", "opp_units_min", "leave_damage", "tribute_type" / "tribute_ap"}. Its once-per-turn parts are
## abilities with the condition {"domain": KEY} (EffectEngine.eval_cond), its trigger (Lightning) a listener with that
## filter.

## True when player p meets condition `dom`: at least dom.min Units on their Field, every one of them of the Type (or
## Race) dom names (current Type / Race, overrides included).
func domain_cond_met(p: int, dom: Dictionary) -> bool:
	var units := field_units(p)
	if units.size() < int(dom.get("min", 2)):
		return false
	for u in units:
		if dom.has("type") and unit_type(u) != String(dom["type"]):
			return false
		if dom.has("race") and unit_race(u) != String(dom["race"]):
			return false
	return true


## True when field card `uid` is a face-up Domain Tesseract in a Power zone whose effects apply (not Debilitated).
func domain_on(uid: int) -> bool:
	return cards.has(uid) and cards[uid]["zone"] == "power" and is_face_up(uid) and not is_debilitated(uid) \
		and not script_of(uid).get("domains", []).is_empty()


## The sub-effects of Domain Tesseract `uid` active now ([] when it is not on, or none holds for its controller).
func domain_active_subs(uid: int) -> Array:
	var out := []
	if not domain_on(uid):
		return out
	for dom in script_of(uid)["domains"]:
		if domain_cond_met(int(cards[uid]["ctl"]), dom):
			out.append(dom)
	return out


## True when Domain Tesseract `uid`'s sub-effect `key` ("FIRE", "GOD"...) is active now.
func domain_active(uid: int, key: String) -> bool:
	for dom in domain_active_subs(uid):
		if String(dom.get("key", "")) == key:
			return true
	return false


## Every active sub-effect on player p's Field (both players when p is -1): [[Tesseract uid, sub-effect], ...].
func domain_actives(p: int = -1) -> Array:
	var out := []
	for q in ([0, 1] if p == -1 else [p]):
		for u in power_cards(q):
			for dom in domain_active_subs(u):
				out.append([u, dom])
	return out


## The Domain Tesseracts (both players' when p is -1) with an active sub-effect that locks `lock` ("spells", "powers",
## "traps", "unit_effects", "tribute", "summon").
func domain_lockers(lock: String, p: int = -1) -> Array:
	var out := []
	for a in domain_actives(p):
		if String(lock) in a[1].get("locks", []) and not out.has(a[0]):
			out.append(a[0])
	return out


## The line of Domain Tesseract `uid`'s Ongoing text for sub-effect `dom` ("Both players cannot set or activate
## Spells"), read from the card text ("● MAGE: ..."), without its final full stop.
func domain_line(uid: int, dom: Dictionary) -> String:
	var tag := "● %s:" % String(dom.get("key", ""))
	for line in String(d(uid).get("ongoing", "")).split("\n"):
		if line.strip_edges().begins_with(tag):
			return line.strip_edges().substr(tag.length()).strip_edges().trim_suffix(".")
	return ""


## Why player p cannot do `lock` now because of an active Domain Tesseract sub-effect ("" when nothing stops them): the
## Race ones lock both players; WATER ("summon") only its controller's opponent while that player has `opp_units_min`
## (3) or more Units.
func domain_lock_reason(p: int, lock: String) -> String:
	for a in domain_actives():
		var u: int = a[0]
		var dom: Dictionary = a[1]
		if not (String(lock) in dom.get("locks", [])):
			continue
		if lock == "summon":
			if int(cards[u]["ctl"]) == p or field_units(p).size() < int(dom.get("opp_units_min", 3)):
				continue
		return "%s: %s" % [name_of(u), domain_line(u, dom)]
	return ""


## Domain Tesseract - Type, WATER: true while player p cannot Summon Units (a Transform of a Unit included).
func domain_summon_locked(p: int) -> bool:
	return domain_lock_reason(p, "summon") != ""


## Domain Tesseract - Type, DARK: the HP Damage the controller of card `uid` takes as it leaves the Field: 3 for each
## active DARK on the Field ("If your card leaves the Field: take -3 HP Damage. If your opponent's card leaves the
## Field: your opponent takes -3 HP Damage": the leaving card's controller takes it either way). Read before the card
## leaves, so a Unit whose departure breaks the condition still counts. The leaving card itself never counts.
func domain_leave_damage(uid: int) -> int:
	var n := 0
	for a in domain_actives():
		if a[0] != uid:
			n += int(a[1].get("leave_damage", 0))
	return n


## Domain Tesseract - Type, EARTH: AP player p gains for Tributing an Earth Unit now: +1 per active EARTH of theirs ("If
## you Tribute an Earth Unit: gain +1 AP"). Read as the Tribute starts (the materials still on the Field).
func domain_tribute_ap(p: int, tributed_type: String) -> int:
	var n := 0
	for a in domain_actives(p):
		var dom: Dictionary = a[1]
		if String(dom.get("tribute_type", "")) != "" and String(dom["tribute_type"]) == tributed_type:
			n += int(dom.get("tribute_ap", 0))
	return n
