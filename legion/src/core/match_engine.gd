class_name MatchEngine
extends SummonOps
## The single authority for one game: validates player commands, resolves turns,
## combat and summons, and produces redacted per-player views.
##
## Usage: var m = MatchEngine.new(); m.setup(decks, first_player, seed, config)
## then m.submit(player, command) -> "" or error, and m.view_for(player).

signal changed

## A summon command's "def" for a unit that cannot be in Defense stance (Mumen's Bounty).
const SUMMON_NO_DEFENSE := "This unit cannot be in Defense stance."
## Unit and Power abilities are not used in the Battle Phase.
const NO_ABILITY_IN_BATTLE := "Unit and Power effects cannot be used in the Battle Phase."
## Refusal of a manual stance change outside its timing (can_change_stance).
const STANCE_PHASE_ONLY := "Stance can only be changed in the Setup Phase, or in the Recovery Phase by a unit summoned in it."
## Refusal of a manual stance change by a Paralysed unit.
const PARALYSED_STANCE := "Paralysed units cannot change stance."
## A summon refused only because every unit zone is taken (GameActionRow shows it as a disabled button).
const NO_FREE_UNIT_ZONE := "No free unit zone."
## The plate button's sacrifice confirmation: this answer goes on, Cancel (or Esc) keeps the unit. And the pick's prompt.
const SACRIFICE_YES := "Sacrifice"
const SACRIFICE_PICK_PROMPT := "Choose a unit to sacrifice."
## Refusal of the sacrifice of a unit that "cannot be Tributed or Sacrificed" (EffectEngine.cannot_be_tributed).
const NO_TRIBUTE_SACRIFICE := "This unit cannot be Tributed or Sacrificed."
## Why a Transform action is refused outside the Setup and Recovery Phases.
const TRANSFORM_MAIN_ONLY := "Transforming is a Summon: only in your Setup or Recovery Phase."
## The two answers of a Transform prompt (the bot always takes TRANSFORM_YES).
const TRANSFORM_YES := "Transform"
const TRANSFORM_SKIP := "Skip"

var first_turn_player: int = 0
var command_count: int = 0
## The dev window's commands (DevCommands) are accepted: only in the developer build, and Series turns it off for a
## network series. Never copied into a look-ahead (clone_for_sim).
var dev_commands: bool = DevMode.enabled()


# ---------------------------------------------------------------- setup

## decks: [Array of card ids, Array of card ids]. Extra-deck ids go to the Extra Deck. cfg["upgrades"]: [Array, Array]
## parallel to the decks, each entry the upgrade keys of that deck copy (Series.deck_upgrades); optional.
func setup(decks: Array, first_player: int, seed_value: int, cfg: Dictionary = {}) -> void:
	CardDB.ensure_loaded()
	config = cfg
	rng.seed = seed_value
	players = [_new_player(0), _new_player(1)]
	var innate := [[], []]
	for p in 2:
		if cfg.has("names"):
			players[p]["name"] = cfg["names"][p]
		var ups: Array = _deck_upgrades_cfg(cfg, p)
		# Seat p's card looks (finish / alt art / border) by card id, cfg "looks".
		var looks: Dictionary = (cfg["looks"][p] if cfg.get("looks") is Array and p < (cfg["looks"] as Array).size()
			and cfg["looks"][p] is Dictionary else {})
		var nth := {}
		# A transformation-only form never starts a game as its own card (an older saved deck or series may list one):
		# it is its base card, which can transform into it. A disabled card (CardDB.is_disabled) is left out: the deck
		# plays without it. (Filtered here by index, not with CardDB.playable_deck, so each copy keeps its own
		# upgrades.)
		var deck: Array = CardDB.sanitize_deck(decks[p])
		for i in deck.size():
			var id := int(deck[i])
			if CardDB.is_disabled(id):
				continue
			var uid := _create_instance(id, p)
			cards[uid]["upgrades"] = CardUpgrades.normalise(id, ups[i] if i < ups.size() else [])
			if not looks.is_empty():
				var look := CardCollection.look_of(looks, id, int(nth.get(id, 0)))
				nth[id] = int(nth.get(id, 0)) + 1
				if not look.is_empty():
					cards[uid]["look"] = look
			if CardDB.is_extra_category(CardDB.get_def(id)["category"]):
				cards[uid]["zone"] = "extra"
				players[p]["extra"].append(uid)
			else:
				players[p]["draw"].append(uid)
				if CardUpgrades.INNATE in cards[uid]["upgrades"]:
					innate[p].append(uid)
		shuffle_array(players[p]["draw"])
		_apply_innate(p, innate[p])
		if cfg.has("start_hp"):
			players[p]["hp"] = cfg["start_hp"]
			players[p]["max_hp"] = int(cfg.get("max_hp", cfg["start_hp"]))   # never healed above it
	first_turn_player = first_player
	active = first_player
	turn = 0
	add_log("Game start. %s goes first." % pname(first_player))
	for p in 2:
		if not innate[p].is_empty():
			# Private: the opponent does not learn which cards start on top.
			add_log("", {p: "Innate: %s start%s on top of your Draw pile." % [", ".join(innate[p].map(func(u): return name_of(u))),
				"s" if innate[p].size() == 1 else ""]})
	_start_turn(first_player)
	run()


## Seat p's per-copy upgrade lists from setup config `upgrades` (empty when absent).
static func _deck_upgrades_cfg(cfg: Dictionary, p: int) -> Array:
	var all_ups = cfg.get("upgrades", [])
	if all_ups is Array and p < all_ups.size() and all_ups[p] is Array:
		return all_ups[p]
	return []


## Innate: after the shuffle, seat p's Innate cards (`uids`, in deck order) go on top of its Draw pile before the
## opening hand, the first of them on the very top (the top of Draw is the end of the array), and the stamp is used.
## Never an Extra Deck card (the caller only lists Draw cards).
func _apply_innate(p: int, uids: Array) -> void:
	if uids.is_empty():
		return
	var draw: Array = players[p]["draw"]
	for u in uids:
		draw.erase(u)
	for i in range(uids.size() - 1, -1, -1):
		draw.append(uids[i])
		cards[uids[i]]["upgrades_used"].append(CardUpgrades.INNATE)


# ---------------------------------------------------------------- turn flow

func _start_turn(p: int) -> void:
	turn += 1
	active = p
	phase = PHASE_MAIN1
	add_log("— Turn %d: %s —" % [turn, pname(p)])
	add_fx({"k": "turn", "p": p, "turn": turn})
	note("turn", {"p": p, "turn": turn})
	# Reset AP to base, then delayed modifiers, then draw, then start-of-turn effects.
	var ap := BASE_AP
	var notes := []
	for m in players[p]["ap_next"]:
		ap += m["n"]
		notes.append("%+d %s" % [m["n"], m["src"]])
	players[p]["ap_next"] = []
	# Mark of Desire (149): "Your Base AP increases by +1 AP". A base change, so copies do not stack.
	if player_has_flag(p, "abyss_ap"):
		ap += 1
		notes.append("+1 Mark of Desire")
	# Shameful Regret (232): "You start a turn with -1 AP", only while it is on the Field; each copy counts.
	var regret := count_flag(p, "shameful_regret")
	if regret > 0:
		ap -= regret
		notes.append("-%d Shameful Regret" % regret)
	players[p]["ap"] = maxi(ap, 0)
	# Display-only bookkeeping: the turn's starting allowance and the most AP held.
	players[p]["ap_start"] = players[p]["ap"]
	players[p]["ap_peak"] = players[p]["ap"]
	add_log("%s AP is set to %d%s." % [possessive(pname(p)), players[p]["ap"], (" (" + ", ".join(notes) + ")") if notes else ""])
	draw_cards(p, BASE_DRAW)
	# Medic heals at the start of its controller's turn, then decrements.
	for u in field_units(p):
		var m := status_count(u, "medic")
		if m > 0:
			status_fx(u, "status_tick", "medic", m)
			if change_hp(p, m, " (Medic on %s)" % name_of(u)):
				return
			decrement_status(u, "medic")
	# Retain: "At the start of your turn: reduce Retain by 1." Every card in its owner's Hand with Retain loses one,
	# after the turn's draw.
	for u in players[p]["hand"]:
		if status_count(u, "retain") > 0:
			decrement_status(u, "retain")
			add_log("", {p: "%s: Retain -1 (now %d)." % [name_of(u), status_count(u, "retain")]})
	for item in players[p]["delayed"]:
		var du: int = item["uid"]
		if cards[du]["zone"] == "spent":
			push_frame(make_frame(du, p, [{"op": "summon", "target": du, "place": "orig", "stance": "choose"}], "%s returns" % name_of(du)))
	players[p]["delayed"] = []
	# Effects "at the start of your next turn" (SpecialOps._op_delay).
	var later: Array = players[p].get("delayed_ops", [])
	players[p]["delayed_ops"] = []
	for i in range(later.size() - 1, -1, -1):
		push_frame(make_frame(int(later[i]["src"]), p, later[i]["ops"], String(later[i]["label"])))
	# Transform prompts come first among the start-of-turn effects, one per transformable unit in Field order; the "at
	# the start of your turn" effects follow (_op_start_turn_effects), and a unit that just transformed skips them
	# this turn. Only the cards whose Transform condition is "at the start of your turn" are asked here
	# (`transform_at_start`); the others Transform through their on-card Transform action while their condition holds.
	var transformers := field_units(p).filter(func(u): return can_transform(u) and script_of(u).get("transform_at_start", false))
	if transformers.is_empty():
		emit("start_turn", {"player": p})
	else:
		push_frame(make_frame(-1, p, [{"op": "start_turn_effects"}], "start of turn"))
		for i in range(transformers.size() - 1, -1, -1):
			push_frame(make_frame(transformers[i], p, [{"op": "transform_offer"}], "Transform %s" % name_of(transformers[i])))
	run()


## "Transform <card> into <next>?" for the frame's unit, at the start of its controller's turn: free (no AP),
## Transform or Skip. Asked only while the unit can still transform. A transformation is a Summon: the new form's On
## Summon effects fire, then the summon-response window opens (SpecialOps.summon_tail). It is not an effect
## activation.
func _op_transform_offer(f: Dictionary, _op: Dictionary) -> int:
	var uid: int = f["src"]
	var ans: Variant = take_answer(f)
	var ok: bool = cards.has(uid) and can_transform(uid) and int(cards[uid]["ctl"]) == int(f["ctl"])
	if ans != null:
		var pick: int = int(ans[0])
		if pick != 0 and ok:
			transform_unit(uid, pick if pick != 1 else -1)
			_splice(f, summon_tail(uid, int(f["ctl"])))
		elif ok:
			add_log("%s does not transform %s." % [pname(f["ctl"]), name_of(uid)])
		return R.CONT
	if not ok:
		return R.CONT
	var choices := transform_choices(uid)
	if choices.is_empty():
		return R.CONT
	if choices.size() > 1:
		# Several versions to choose from: one answer per version, then Skip.
		var vopts := []
		for t in choices:
			vopts.append({"v": t, "label": "%s %s" % [TRANSFORM_YES, String(CardDB.get_def(t)["name"])]})
		vopts.append({"v": 0, "label": TRANSFORM_SKIP})
		return ask(f, f["ctl"], "transform", "Transform %s?" % name_of(uid), vopts, 1, 1, false)
	var to: int = choices[0]
	return ask(f, f["ctl"], "transform", "Transform %s into %s?" % [name_of(uid), String(CardDB.get_def(to)["name"])],
		[{"v": 1, "label": TRANSFORM_YES}, {"v": 0, "label": TRANSFORM_SKIP}], 1, 1, false, {"transform_to": to})


## The on-card Transform action of a card whose Transform condition is a state ("If you Control ..."), usable whenever
## it holds in its controller's Setup or Recovery Phase (a transformation is a Summon). Free, not once per turn, no
## activation window. `then`: what the Transform text does after transforming, before the new form's On Summon effects
## and the summon-response window. A card with several versions (transform_choices) lets the player pick one
## (cancellable, nothing paid yet). A Power's transformation is not a Summon: no On Summon effects and no
## summon-response window.
func _op_transform(f: Dictionary, op: Dictionary) -> int:
	var uid: int = f["src"]
	if not cards.has(uid) or not can_transform(uid) or int(cards[uid]["ctl"]) != int(f["ctl"]):
		f["committed"] = true
		return R.END
	var choices := transform_choices(uid)
	var to := -1
	var ans: Variant = take_answer(f)
	if ans != null:
		to = int(ans[0])
	elif choices.size() > 1:
		var opts := []
		for t in choices:
			opts.append({"v": t, "label": String(CardDB.get_def(t)["name"])})
		return ask(f, f["ctl"], "mode", "Transform %s into which version?" % name_of(uid), opts, 1, 1, true, {"transform_versions": true})
	elif choices.size() == 1:
		to = choices[0]
	f["committed"] = true
	if not (to in choices):
		return R.END
	transform_unit(uid, to)
	var tail: Array = summon_tail(uid, int(f["ctl"])) if is_unit(uid) else []
	_splice(f, op.get("then", []) + tail)
	return R.CONT


## The start-of-turn triggers after the Transform prompts. A unit that transformed this turn does not fire its new
## form's "at the start of your turn" effects until its controller's next turn.
func _op_start_turn_effects(f: Dictionary, _op: Dictionary) -> int:
	emit("start_turn", {"player": f["ctl"]})
	trigger_queue = trigger_queue.filter(func(t): return not (String(t["event"].get("name", "")) == "start_turn" \
			and cards.has(int(t["uid"])) and int(cards[int(t["uid"])].get("transformed_turn", -1)) == turn))
	return R.CONT


## Advances to the next phase, or ends the turn from Main Phase 2.
func _advance_phase() -> void:
	match phase:
		PHASE_MAIN1:
			if turn == 1:
				phase = PHASE_MAIN2
				add_log("No Battle Phase on the first turn. Recovery Phase.")
			elif battle_blocked(active):
				phase = PHASE_MAIN2   # Instant Gratification (228)
				add_log("%s cannot enter the Battle Phase this turn. Recovery Phase." % pname(active))
			else:
				phase = PHASE_BATTLE
				add_log("Battle Phase.")
			add_fx({"k": "phase", "phase": phase, "turn": turn})
		PHASE_BATTLE:
			phase = PHASE_MAIN2
			add_log("Recovery Phase.")
			add_fx({"k": "phase", "phase": phase, "turn": turn})
		PHASE_MAIN2:
			_end_turn()


func _end_turn() -> void:
	var p := active
	phase = PHASE_END
	add_log("End of turn.")
	emit("end_turn", {"player": p})
	push_frame(make_frame(-1, p, [{"op": "end_turn_statuses"}, {"op": "discard_hand"}, {"op": "next_turn"}], "end of turn"))
	run()


# End-turn triggers, then status decrements, then discard.
func _op_end_turn_statuses(_f: Dictionary, _op: Dictionary) -> int:
	var p := active
	for u in field_units(p):
		var po := status_count(u, "poison")
		if po > 0:
			status_fx(u, "status_tick", "poison", po)
			if change_hp(p, -po, " (Poison on %s)" % name_of(u)):
				return R.END
			decrement_status(u, "poison")
		for s in ["paralyse", "debilitate"]:
			if status_count(u, s) > 0:
				decrement_status(u, s)
				add_log("%s: %s -1 (now %d)." % [name_of(u), CardDB.status_name(s), status_count(u, s)])
	return R.CONT


func _op_discard_hand(_f: Dictionary, _op: Dictionary) -> int:
	var p := active
	var discarded := 0
	for u in players[p]["hand"].duplicate():
		# Retain: "This card is not discarded at the end of your turn." It decays at the start of its owner's turn
		# (_start_turn).
		if status_count(u, "retain") > 0:
			add_log("%s retains a card." % pname(p), {p: "You retain %s." % name_of(u)})
		else:
			move_to_pile(u, "spent")
			cards[u]["st"] = {}
			discarded += 1
	if discarded > 0:
		add_log("%s discards %d card%s to Spent." % [pname(p), discarded, "" if discarded == 1 else "s"])
		add_fx({"k": "discard", "p": p, "n": discarded})
	return R.CONT


func _op_next_turn(f: Dictionary, _op: Dictionary) -> int:
	var p := active
	# Expire turn-limited effects.
	for u in cards:
		var inst: Dictionary = cards[u]
		inst["mods"] = inst["mods"].filter(func(m): return m["until"] != "turn")
	swapped = {}
	for u in cards:
		for m in cards[u]["mods"]:
			m.erase("pre_swap")
	# "Skip for the rest of this turn" ends with the turn.
	for pl in players:
		pl["trap_pass_turn"] = -1
	# Cards controlled until the end of this turn go back: units (Hypnotise), then Powers (A Great Heist).
	for u in all_field_units():
		if cards[u]["control_until"] == turn:
			_return_to_owner(u)
	for u in power_cards(0) + power_cards(1):
		if cards[u]["control_until"] == turn:
			_return_to_owner(u)
	stack.erase(f)
	_start_turn(opp(p))
	return R.WAIT if not pending.is_empty() else R.STAY


## Unit or Power `u`, controlled until the end of this turn, returns to its owner's control in the zone it came from. With
## that zone taken a Power goes to their first free Power zone; a Unit, or a Power with none free, goes to their Spent.
## Presentation event {"k": "control", "from", "to" ({} when it goes to Spent), "p": owner, "id", "back": true, "dest":
## its zone kind | "spent"}.
func _return_to_owner(u: int) -> void:
	var inst: Dictionary = cards[u]
	var owner: int = inst["owner"]
	var kind: String = inst["zone"]
	var zones := "powers" if kind == "power" else "units"
	inst["control_until"] = -1
	var home: int = inst.get("control_slot", -1)
	inst.erase("control_slot")
	var from := fx_pos(u)
	if home != -1 and players[owner][zones][home] != -1:
		home = -1
	if home == -1 and kind == "power":
		home = (free_power_slots(owner) + [-1])[0]
	if home == -1:
		add_log(("%s cannot return (no free Power zone) and is sent to Spent." if kind == "power"
			else "%s cannot return to its zone (now occupied) and is sent to Spent.") % name_of(u))
		_leave_field(u, "spent")
		add_fx({"k": "control", "from": from, "to": {}, "p": owner, "id": d(u)["id"], "back": true, "dest": "spent"})
		return
	_take_over(u, owner, home, zones)
	add_log("%s returns to %s control." % [name_of(u), possessive(pname(owner))])
	add_fx({"k": "control", "from": from, "to": fx_pos(u), "p": owner, "id": d(u)["id"], "back": true, "dest": kind})


# ---------------------------------------------------------------- commands

## Validates and executes a player command. Returns "" or an error message.
func submit(p: int, cmd: Dictionary) -> String:
	if winner != -1:
		return "The game is over."
	cmd = normalise_cmd(cmd)
	var t: String = cmd["t"]
	if t == "choose":
		var values: Array = cmd.get("values", [])
		if cmd.has("indices"):
			# Clients answer by option index so hidden uids never leave the authority.
			if pending.is_empty() or pending["id"] != cmd.get("id", -1):
				return "No such pending choice."
			values = []
			for i in cmd["indices"]:
				if i < 0 or i >= pending["options"].size():
					return "Invalid option."
				values.append(pending["options"][i]["v"])
		var e := answer_choice(p, cmd.get("id", -1), values)
		if e == "":
			_after_command()
		return e
	if t == "cancel":
		var e2 := cancel_choice(p, cmd.get("id", -1))
		if e2 == "":
			_after_command()
		return e2
	if t == "trap_prompts":
		# A seat's own setting, allowed at any time (also during the opponent's turn or a pending choice); never
		# logged, so the opponent does not learn it.
		var e3 := set_trap_prompts(p, cmd.get("mode", ""))
		if e3 == "":
			_after_command()
		return e3
	if DevCommands.is_dev(cmd):
		var e4 := DevCommands.apply(self, p, cmd)   # direct edits, no effects or windows; any seat, any time
		if e4 == "":
			_after_command()
		return e4
	if t == "concede":
		note("concede", {"p": p})
		end_game(opp(p), "%s conceded" % pname(p))
		_after_command()
		return ""
	var err := validate(p, cmd)
	if err != "":
		return err
	_execute(p, cmd)
	_after_command()
	return ""


func _after_command() -> void:
	command_count += 1
	note_seen()
	changed.emit()


## A copy of command `cmd` with every field the rules read in its own type, whatever a client sent (JSON makes every
## number a float): the one place an untrusted command is converted. Other fields are kept as they came; "stance" is
## checked by validate, which refuses anything but its two values.
static func normalise_cmd(cmd: Dictionary) -> Dictionary:
	var out := cmd.duplicate()
	out["t"] = str(cmd.get("t", ""))
	for k in ["uid", "idx", "target", "id"]:
		if out.has(k):
			out[k] = _whole(out[k])
	for k in ["values", "indices"]:
		if out.has(k):
			out[k] = (out[k] as Array).map(_whole) if out[k] is Array else []
	if out.has("mode"):
		out["mode"] = str(out["mode"])
	return out


## `v` as a whole number; -1 (no card, no choice) for anything that is not one.
static func _whole(v: Variant) -> int:
	return int(v) if v is int or v is float or v is String else -1


## Returns "" if the command is legal right now for player p, else a reason.
func validate(p: int, cmd: Dictionary) -> String:
	if not pending.is_empty():
		return "Waiting for %s." % ("your choice" if pending["player"] == p else "the opponent")
	if not stack.is_empty():
		return "An effect is resolving."
	if p != active:
		return "It is not your turn."
	var t: String = cmd.get("t", "")
	if t == "next_phase":
		return ""
	if t == "sacrifice_pick":
		return sacrifice_pick_check(p)
	var uid: int = cmd.get("uid", -1)
	if not cards.has(uid):
		return "Unknown card."
	var inst: Dictionary = cards[uid]
	var main := phase in [PHASE_MAIN1, PHASE_MAIN2]
	var own_turn_phase := phase in [PHASE_MAIN1, PHASE_BATTLE, PHASE_MAIN2]
	var df := d(uid)
	# A summon, Arcane or Spirit summon command may name its stance ("Summon Attack" / "Summon Defense"). A unit that
	# cannot be in Defense stance is refused only after the card was found in the player's own Hand / Extra Deck
	# (_summon_stance_check), so a probe of a hidden card learns nothing.
	if cmd.has("stance"):
		if not (t in ["summon", "arcane", "spirit"]) or not (cmd["stance"] is String) or not (cmd["stance"] in ["atk", "def"]):
			return "Invalid stance."
	match t:
		"summon":
			if inst["owner"] != p or inst["zone"] != "hand": return "Card is not in your Hand."
			if not is_unit(uid) or is_extra(uid): return "Not a unit you can normal summon."
			if not main: return "Units can only be summoned in the Setup or Recovery Phase."
			if free_unit_slots(p).is_empty(): return NO_FREE_UNIT_ZONE
			if current_cost(uid) > players[p]["ap"]: return "Not enough AP (%d needed)." % current_cost(uid)
			if type_summon_locked(p, unit_type(uid)): return "Your opponent's Bahatia prevents summoning %s units." % unit_type(uid)
			var why_dw := domain_lock_reason(p, "summon")      # Domain Tesseract - Type, Water line
			if why_dw != "": return why_dw
			var why_mz := zero_cost_lock_reason(p, uid)        # Mark of Desire (149)
			if why_mz != "": return why_mz
			return _summon_stance_check(uid, cmd)
		"set":
			if inst["owner"] != p or inst["zone"] != "hand": return "Card is not in your Hand."
			if not (df["category"] in ["spell", "trap"]): return "Only Spells and Traps can be set."
			if not main: return "Cards can only be set in the Setup or Recovery Phase."
			if player_has_flag(opp(p), "no_set"): return "Draw Virus: you cannot set cards."
			# Domain Tesseract - Race, Mage / Warrior lines: "Both players cannot set or activate Spells / Traps."
			var why_ds := domain_lock_reason(p, "spells" if df["category"] == "spell" else "traps")
			if why_ds != "": return why_ds
			var why_ms := zero_cost_lock_reason(p, uid)        # Mark of Desire (149)
			if why_ms != "": return why_ms
			if current_cost(uid) > players[p]["ap"]: return "Not enough AP (%d needed)." % current_cost(uid)
			if free_backrow_slots(p).is_empty(): return "No free Trap/Spell zone."
			return ""
		"cast":
			if inst["owner"] != p or inst["zone"] != "hand": return "Card is not in your Hand."
			if df["category"] != "spell": return "Not a Spell."
			# Nothing is played from the Hand in the Battle Phase; only cards already on the Field (abilities, Traps)
			# act there.
			if not main: return "Spells in your Hand can only be cast in the Setup or Recovery Phase."
			if current_cost(uid) > players[p]["ap"]: return "Not enough AP (%d needed)." % current_cost(uid)
			var why_dc := domain_lock_reason(p, "spells")      # Domain Tesseract - Race, Mage line
			if why_dc != "": return why_dc
			var why_mc := zero_cost_lock_reason(p, uid)        # Mark of Desire (149)
			if why_mc != "": return why_mc
			return _spell_target_check(p, uid)
		"activate_set":
			if inst["ctl"] != p or inst["zone"] != "backrow": return "Not your set card."
			if df["category"] != "spell": return "Only set Spells are activated manually; Traps respond to events."
			# No Spells in the Battle Phase, set ones included.
			if not main: return "Spells can only be activated in the Setup or Recovery Phase."
			var why_da := domain_lock_reason(p, "spells")      # Domain Tesseract - Race, Mage line
			if why_da != "": return why_da
			return _spell_target_check(p, uid)
		"power":
			if inst["owner"] != p or inst["zone"] != "hand": return "Card is not in your Hand."
			if df["category"] != "power": return "Not a Power."
			if not main: return "Powers are played in the Setup or Recovery Phase."
			if current_cost(uid) > players[p]["ap"]: return "Not enough AP (%d needed)." % current_cost(uid)
			if free_power_slots(p).is_empty(): return "No free Power zone."
			var why_dp := domain_lock_reason(p, "powers")      # Domain Tesseract - Race, Dragon line
			if why_dp != "": return why_dp
			return power_play_blocked(uid, p)   # Mark of Desire (149), The Old Way (210)
		"ability":
			if inst["ctl"] != p or not (inst["zone"] in ["unit", "power"]): return "Not your card on the Field."
			if not own_turn_phase: return "Abilities are used during your turn."
			# No Unit or Power effect is activated in the Battle Phase. Traps still respond and triggered effects (On
			# Summon, On Leave, battle triggers) still resolve. (A Transform action is a Summon, refused outside the
			# Setup / Recovery Phase as such, below.)
			if is_debilitated(uid): return "Debilitated: effects suppressed."
			var abilities: Array = script_of(uid).get("abilities", [])
			var idx: int = cmd.get("idx", 0)
			if idx < 0 or idx >= abilities.size(): return "No such ability."
			if phase == PHASE_BATTLE and not abilities[idx].get("transform", false): return NO_ABILITY_IN_BATTLE
			if abilities[idx].get("transform", false):
				if not main: return TRANSFORM_MAIN_ONLY
				if not can_transform(uid): return "This unit cannot Transform." if inst["zone"] == "unit" else "This card cannot Transform."
			elif inst["zone"] == "unit":
				# Domain Tesseract - Race, Beast line: "Both players cannot activate Unit Effects." (A Transform is a Summon.)
				var why_db := domain_lock_reason(p, "unit_effects")
				if why_db != "": return why_db
			elif inst["zone"] == "power":
				# Domain Tesseract - Race, Dragon line: "Both players cannot activate Powers" covers playing a Power
				# and using its effect.
				var why_dpa := domain_lock_reason(p, "powers")
				if why_dpa != "": return why_dpa
			return _ability_check(p, uid, idx, abilities[idx])
		"stance":
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			if status_count(uid, "paralyse") > 0: return PARALYSED_STANCE
			if not can_change_stance(uid): return STANCE_PHASE_ONLY
			if has_flag(uid, "no_defense") and inst["stance"] == "atk": return "This unit cannot be in Defense stance."
			if inst["stance"] == "def" and attack_stance_locked(uid): return "%s cannot be in Attack stance while it is protected by a Dragon." % name_of(uid)
			return ""
		"attack":
			return _attack_check(p, uid, cmd.get("mode", ""))
		"sacrifice":
			return sacrifice_check(p, uid)
		"move":
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			if not main: return "Nimble moves are only allowed in the Setup or Recovery Phase."
			if status_count(uid, "nimble") <= 0: return "Requires Nimble."
			if status_count(uid, "paralyse") > 0: return "Paralysed units cannot move."
			if inst["moved_turn"] == turn: return "Nimble: already moved this turn."
			if _adjacent_free(uid).is_empty(): return "No adjacent empty zone."
			return ""
		"arcane", "spirit":
			if inst["owner"] != p or inst["zone"] != "extra": return "Card is not in your Extra Deck."
			if df["category"] != t: return "Not a %s unit." % t.capitalize()
			var why_x := _extra_timing_check(p, uid)
			if why_x != "": return why_x
			# A Spirit's materials come from Spent and free no zone (an Arcane's Rune unit leaves the Field and does).
			if t == "spirit" and free_unit_slots(p).is_empty(): return NO_FREE_UNIT_ZONE
			var why_s := _summon_stance_check(uid, cmd)
			if why_s != "": return why_s
			if t == "arcane" and _arcane_materials(p, uid).is_empty(): return "No unit with enough Runes."
			# Some Spent units' current costs must total exactly the requirement.
			if t == "spirit" and not spirit_payable(p, int(extra_cost(uid))): return "No Spent units' current costs total exactly %d." % int(extra_cost(uid))
			return ""
		"arcane_tribute":
			# The Arcane summon started from the unit with the Runes; "target" is the Arcane unit in the Extra Deck it
			# is tributed for. Without a target the player then picks the Arcane unit (arcane_pick).
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			var r: int = cmd.get("target", -1)
			if r == -1:
				if not arcane_tribute_targets(p, uid).is_empty(): return ""
				for rr in players[p]["extra"]:
					if category(rr) == "arcane" and _extra_timing_check(p, rr) != "": return _extra_timing_check(p, rr)
				return "This unit does not have enough Runes for an Arcane unit in your Extra Deck."
			if not cards.has(r) or not (r in players[p]["extra"]) or category(r) != "arcane": return "Not an Arcane unit in your Extra Deck."
			var why := validate(p, {"t": "arcane", "uid": r})
			if why != "": return why
			if not (uid in _arcane_materials(p, r)): return "This unit does not have enough Runes."
			return ""
	return "Unknown command."


## Timing and lock reasons an Extra Deck unit `uid` of player p cannot be special summoned now
## ("" when it may): no Extra Deck summons in the Battle Phase, Setup / Recovery Phase only, and
## an opposing Bahatia's Type lock. Shared by the summon commands and the Arcane Tribute pick.
func _extra_timing_check(p: int, uid: int) -> String:
	if extra_summons_locked(): return NO_EXTRA_IN_BATTLE
	if not (phase in [PHASE_MAIN1, PHASE_MAIN2]): return "Special summons from the Extra Deck follow normal summon timing (Setup or Recovery Phase)."
	if type_summon_locked(p, unit_type(uid)): return "Your opponent's Bahatia prevents summoning %s units." % unit_type(uid)
	# Domain Tesseract - Type, Water line stops Summons; - Race's Monster line stops Tributes, and every Arcane and
	# Spirit Summon Tributes.
	for lock in ["summon", "tribute"]:
		var why := domain_lock_reason(p, lock)
		if why != "": return why
	return ""


## The Arcane units in player p's Extra Deck that unit `mat` could be tributed for right now (enough Runes, summon
## timing and Type locks allow), in Extra Deck order.
func arcane_tribute_targets(p: int, mat: int) -> Array:
	var out := []
	if not cards.has(mat) or cards[mat]["ctl"] != p or cards[mat]["zone"] != "unit":
		return out
	for r in players[p]["extra"]:
		if category(r) == "arcane" and _extra_timing_check(p, r) == "" and mat in _arcane_materials(p, r):
			out.append(r)
	return out


## Why player p may not sacrifice unit `uid` now ("" when they may): their own unit on the Field, in the Setup or
## Recovery Phase, not summoned this turn, not Debilitated, not borrowed. Turn, pending and stack checks are the
## caller's (validate).
func sacrifice_check(p: int, uid: int) -> String:
	var inst: Dictionary = cards[uid]
	if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
	if not (phase in [PHASE_MAIN1, PHASE_MAIN2]): return "Sacrifice is only allowed in the Setup or Recovery Phase (proposal P-21)."
	if cannot_be_tributed(uid): return NO_TRIBUTE_SACRIFICE
	if inst["summoned_turn"] == turn: return "A unit summoned this turn cannot be sacrificed."
	if is_debilitated(uid): return "Debilitated units cannot be sacrificed."
	if inst["control_until"] != -1: return "A temporarily controlled unit cannot be sacrificed."
	return ""


## The units player p could sacrifice now, in Field order.
func sacrificable_units(p: int) -> Array:
	return field_units(p).filter(func(u): return sacrifice_check(p, u) == "")


## Why the plate's "Sacrifice Unit" button cannot start a sacrifice now ("" when it can): no unit on the Field, the
## phase, or the one reason every unit shares (else a general reason).
func sacrifice_pick_check(p: int) -> String:
	var units := field_units(p)
	if units.is_empty():
		return "You have no unit on the Field to sacrifice."
	var reasons := {}
	for u in units:
		var why := sacrifice_check(p, u)
		if why == "":
			return ""
		reasons[why] = true
	if reasons.size() == 1:
		return String(reasons.keys()[0])
	return "None of your units can be sacrificed now."


func _spell_target_check(p: int, uid: int) -> String:
	var entry := script_of(uid)
	if entry.is_empty() or not entry.has("spell"):
		return "This card's effect is not implemented yet."
	var f := make_frame(uid, p, [], "")
	var why := _lead_target_check(f, entry["spell"])
	if why != "":
		return why
	# `spell_cond` (Taunt, 231): a condition on the whole board the Spell needs (e.g. a target for a second, later
	# choice), checked like its first target.
	if entry.has("spell_cond") and not eval_cond(f, entry["spell_cond"]):
		return String(entry.get("spell_cond_msg", "No legal target."))
	if column_summon_blocked(f, entry["spell"]):
		return "No free zone in this column."
	# Hypnotise needs a zone on your side to put the unit in.
	for op in entry["spell"]:
		if op["op"] == "take_control" and free_unit_slots(p).is_empty():
			return "No free zone on your side."
	return _fusion_check(p, uid, entry["spell"], false)


## Why the first target an effect asks for cannot be chosen now in frame `f` ("" when it can): a required choice with no
## candidate, or a condition before it that fails. Checked up to that choice, or to a draw (what follows may pick the
## drawn card).
func _lead_target_check(f: Dictionary, ops: Array) -> String:
	for op in ops:
		if op["op"] == "draw":
			break
		if op["op"] == "choose" and not op.get("optional", false):
			return "No legal target." if select(f, op["sel"]).is_empty() else ""
		if op["op"] == "require" and op.has("cond") and not eval_cond(f, op["cond"]):
			return "Condition not met."
	return ""


## Why the Fusion in effect `ops` of card `uid` (`ability`: an activated ability, else a Spell) cannot be made by player p
## now; "" when it can or the effect has none.
func _fusion_check(p: int, uid: int, ops: Array, ability: bool) -> String:
	var fop := _fusion_op(ops)
	if fop.is_empty():
		return ""
	if extra_summons_locked():
		return NO_EXTRA_IN_BATTLE
	if _method_fusion_candidates(p, uid, fop, ability and _leaves_before_fusion(ops), ability).is_empty():
		return "No Fusion unit can be summoned."
	return ""


## The Fusion op of effect `ops`, or {}.
static func _fusion_op(ops: Array) -> Dictionary:
	for op in ops:
		if op["op"] == "fusion":
			return op
	return {}


## True when effect `ops` moves or destroys its own card before its Fusion: the paying unit leaves the Field (never a
## material; it frees its own zone).
static func _leaves_before_fusion(ops: Array) -> bool:
	for op in ops:
		if op["op"] == "fusion":
			break
		if op["op"] in ["move", "destroy"] and op.get("target", "") == "self":
			return true
	return false


## The Fusion methods player p can activate right now that have a summonable Fusion unit. One entry per method: {"t":
## "cast" | "activate_set" | "ability", "uid": method card, "idx": ability index (abilities only), "targets": [Fusion
## units in p's Extra Deck]}. Legality is the activation's own: validate() (timing, phase, AP, once-per-turn,
## Debilitate, pending choices / resolving effects) and the same fusion_candidates() the summon uses (distinct
## current-stat materials, zone after Field materials leave).
func fusion_methods(p: int) -> Array:
	var cmds := []
	for u in players[p]["hand"]:
		if category(u) == "spell":
			cmds.append({"t": "cast", "uid": u})
	for u in backrow_cards(p):
		if category(u) == "spell":
			cmds.append({"t": "activate_set", "uid": u})
	for u in field_units(p) + power_cards(p):
		var abilities: Array = script_of(u).get("abilities", [])
		for i in abilities.size():
			cmds.append({"t": "ability", "uid": u, "idx": i})
	var out := []
	for cmd in cmds:
		var ops: Array = script_of(cmd["uid"]).get("spell", []) if cmd["t"] != "ability" else script_of(cmd["uid"])["abilities"][cmd["idx"]]["ops"]
		var fop := _fusion_op(ops)
		if fop.is_empty() or validate(p, cmd) != "":
			continue
		var ability: bool = cmd["t"] == "ability"
		var targets := _method_fusion_candidates(p, cmd["uid"], fop, ability and _leaves_before_fusion(ops), ability)
		if not targets.is_empty():
			var e: Dictionary = cmd.duplicate()
			e["targets"] = targets
			out.append(e)
	return out


func _ability_check(p: int, uid: int, idx: int, ab: Dictionary) -> String:
	if ab.get("opt", false) and cards[uid]["opt"].get(idx, -1) == turn:
		return "Already used this turn."
	var cost: Dictionary = ab.get("cost", {})
	if cost.get("ap", 0) > players[p]["ap"]:
		return "Not enough AP."
	var f := make_frame(uid, p, [], "")
	if ab.has("cond") and not eval_cond(f, ab["cond"]):
		return "Condition not met."
	var why := _lead_target_check(f, ab["ops"])
	if why != "":
		return why
	if column_summon_blocked(f, ab["ops"]):
		return "No free zone in this column."
	return _fusion_check(p, uid, ab["ops"], true)


## The Fusion units method card `uid`'s fusion op `fop` could summon for p. `leaves`: an ability that
## exhausts/destroys its unit before the Fusion (a cost: never a material, its zone is free); `not_self`: never a
## material, stays until the summon; `self_material` (Void Basilisk): it may be a material, and leaves the Field
## either way (cost or Tribute).
func _method_fusion_candidates(p: int, uid: int, fop: Dictionary, leaves: bool, ability: bool) -> Array:
	if ability and fop.get("self_material", false):
		return fusion_candidates(p, fop["sources"], -1, false, uid)
	var not_self: bool = leaves or (ability and fop.get("not_self", false))
	return fusion_candidates(p, fop["sources"], uid if not_self else -1, leaves)


func _execute(p: int, cmd: Dictionary) -> void:
	var uid: int = cmd.get("uid", -1)
	match String(cmd["t"]):
		"next_phase":
			_advance_phase()
		"summon":
			push_frame(make_frame(uid, p, [
				{"op": "pick_slot", "zone": "unit", "as": "slot", "cancellable": true},
				_stance_op(cmd),
				{"op": "pay", "target": "self"},
				{"op": "place", "target": "self", "slot": "$slot", "stance": "$stance"},
			] + summon_tail(uid, p), "summon " + name_of(uid)))
		"set":
			push_frame(make_frame(uid, p, [
				{"op": "pick_slot", "zone": "backrow", "as": "slot", "cancellable": true},
				{"op": "pay", "target": "self"},
				{"op": "set_card", "slot": "$slot"},
			], "set a card"))
		"cast":
			var sp := _lead_choices(script_of(uid)["spell"])
			sp[0] += _fusion_lead(script_of(uid)["spell"], sp[0], false)
			push_frame(make_frame(uid, p, sp[0] + [{"op": "pay", "target": "self"}] + _spell_ops(uid, sp[1]), name_of(uid)))
		"activate_set":
			var sp2 := _lead_choices(script_of(uid)["spell"])
			sp2[0] += _fusion_lead(script_of(uid)["spell"], sp2[0], false)
			push_frame(make_frame(uid, p, sp2[0] + [{"op": "flip_set_spell"}] + _spell_ops(uid, sp2[1]), name_of(uid)))
		"power":
			push_frame(make_frame(uid, p, [
				{"op": "pick_slot", "zone": "power", "as": "slot", "cancellable": true},
				{"op": "pay", "target": "self"},
				{"op": "place_power", "slot": "$slot"},
				# "play": the Power is being played, not its effect activated (Hot Stove).
				{"op": "window", "event": {"name": "activate", "player": p, "card": uid, "play": true, "text": "%s plays Power %s" % [pname(p), name_of(uid)]}},
				{"op": "check_negated"},
				# A placed Power is "played" (a negated play ended the frame above): its "On Summon/Play" effects
				# resolve, then its play-time upgrades.
				{"op": "played", "target": uid},
				{"op": "upgrades", "target": uid, "p": p},
			], name_of(uid)))
		"ability":
			var idx: int = cmd.get("idx", 0)
			var ab: Dictionary = script_of(uid)["abilities"][idx]
			if ab.get("transform", false):
				# A Transform action is a Summon, not an effect activation (no activate window).
				push_frame(make_frame(uid, p, ab["ops"].duplicate(true), "%s: Transform" % name_of(uid)))
			else:
				_push_ability(p, uid, idx, ab)
		"stance":
			cards[uid]["stance_turn"] = turn
			_flip_stance(uid)
		"attack":
			# An optional "mode" ("unit" / "direct") narrows the targets of a unit that may attack directly; see
			# BattleOps.attack_modes.
			push_frame(make_frame(uid, p, [{"op": "attack_target", "as": "target", "mode": cmd.get("mode", "")}, {"op": "attack_declare"},
				{"op": "attack_window"}, {"op": "battle"}], "attack with " + name_of(uid)))
		"sacrifice":
			push_frame(make_frame(uid, p, [{"op": "sacrifice", "target": "self"}], "sacrifice " + name_of(uid)))
		"sacrifice_pick":
			# The plate's Sacrifice Unit button: pick the unit, confirm, then the same sacrifice.
			push_frame(make_frame(-1, p, [{"op": "sacrifice_pick", "cancellable": true},
				{"op": "sacrifice_confirm"}, {"op": "sacrifice", "target": "self"}], "the sacrifice"))
		"move":
			push_frame(make_frame(uid, p, [{"op": "pick_slot", "zone": "adjacent", "as": "slot", "cancellable": true},
				{"op": "move_slot", "slot": "$slot", "nimble": true}], "move " + name_of(uid)))
		"arcane":
			_push_arcane(p, uid, cmd, -1)
		"arcane_tribute":
			var target: int = cmd.get("target", -1)
			if target == -1:
				# One "Arcane Summon" action; the Arcane unit is chosen in the card select tray.
				push_frame(make_frame(uid, p, [{"op": "arcane_pick", "mat": uid, "cancellable": true}], "Arcane summon"))
			else:
				_push_arcane(p, target, cmd, uid)
		"spirit":
			push_frame(make_frame(uid, p, [{"op": "spirit_materials", "as": "mats", "cancellable": true},
				{"op": "pick_slot", "zone": "unit", "as": "slot", "cancellable": true},
				_stance_op(cmd),
				{"op": "tribute", "target": "$mats", "to": "exhaust"},
				{"op": "place", "target": "self", "slot": "$slot", "stance": "$stance"},
				{"op": "tribute_events"}] + summon_tail(uid, p), "Spirit summon " + name_of(uid)))
	run()


## Pushes the frame of activated ability `idx` of `uid` (targets, cost, activation window, effect).
func _push_ability(p: int, uid: int, idx: int, ab: Dictionary) -> void:
	# Targets/modes first and cancellable; the cost is paid once they are confirmed.
	var split := _lead_choices(ab["ops"])
	var flead := _fusion_lead(ab["ops"], split[0], true)
	split[0] += flead
	var ops: Array = split[0] + [{"op": "ability_cost", "idx": idx}]
	# A Fusion method's self-destruction / exhaustion placed before its Fusion is a cost, paid with the AP/HP cost
	# right after the committing stance, before the window. (Seppuku and Void Basilisk do it after the summon, in the
	# op's `then`.)
	if not flead.is_empty():
		while not split[1].is_empty() and split[1][0]["op"] in ["move", "destroy"] and split[1][0].get("target", "") == "self":
			ops.append(split[1].pop_front())
	ops.append({"op": "window", "event": {"name": "activate", "player": p, "card": uid, "text": "%s activates %s" % [pname(p), name_of(uid)]}})
	ops.append({"op": "check_negated"})
	ops += split[1]
	ops += replay_op(uid, ab["ops"])   # Replay: the ability's effect once more
	var af := make_frame(uid, p, ops, "%s: %s" % [name_of(uid), ab.get("label", "ability")])
	af["is_ability"] = true   # its "effect_activated" says so (Domain Tesseract - Lightning: a Power's ability)
	push_frame(af)


## A Fusion method's choices (Fusion unit, materials, zone, stance) lead its frame, cancellable, before any cost,
## self-destruction or response window. Empty when the effect has other lead choices or no Fusion. `ability`: a "move /
## destroy self" before the Fusion is a cost, so the paying unit leaves.
func _fusion_lead(ops: Array, lead: Array, ability: bool) -> Array:
	var fop := _fusion_op(ops)
	if not lead.is_empty() or fop.is_empty():
		return []
	if ability and fop.get("self_material", false):
		return [{"op": "fusion_pick", "sources": fop["sources"], "exclude_self": false, "self_material": true,
			"frees_zone": true, "cancellable": true}]
	var leaves := ability and _leaves_before_fusion(ops)
	return [{"op": "fusion_pick", "sources": fop["sources"], "exclude_self": leaves or (ability and fop.get("not_self", false)),
		"frees_zone": leaves, "cancellable": true}]


## The Arcane summon of Extra Deck unit `uid`; `mat` (or -1 to choose) is the tributed unit.
func _push_arcane(p: int, uid: int, cmd: Dictionary, mat: int) -> void:
	push_frame(make_frame(uid, p, _arcane_ops(p, uid, mat, cmd), "Arcane summon " + name_of(uid)))


## The ops of Arcane unit `uid`'s summon by player p with material `mat` (-1: the player chooses it).
func _arcane_ops(p: int, uid: int, mat: int, cmd: Dictionary = {}) -> Array:
	return [{"op": "arcane_material", "as": "mat", "cancellable": true, "preset": mat},
		{"op": "pick_slot", "zone": "unit", "as": "slot", "cancellable": true, "freeing": "$mat"},
		_stance_op(cmd, mat != -1),
		{"op": "tribute", "target": "$mat", "arcane": true},
		{"op": "place", "target": "self", "slot": "$slot", "stance": "$stance"},
		{"op": "tribute_events"}] + summon_tail(uid, p)


## An Arcane Tribute started from unit op.mat without a target asks which Arcane unit to summon, in the card select
## tray (always, even with one candidate, so the flow is the same every time). The answer turns this frame into that
## unit's Arcane summon.
func _op_arcane_pick(f: Dictionary, op: Dictionary) -> int:
	var mat: int = int(op["mat"])
	var ans: Variant = take_answer(f)
	if ans != null:
		var r: int = int(ans[0])
		f["src"] = r
		f["label"] = "Arcane summon " + name_of(r)
		_splice(f, _arcane_ops(f["ctl"], r, mat))
		return R.CONT
	var opts := []
	for r in arcane_tribute_targets(f["ctl"], mat):
		opts.append(card_option(r))
	if opts.is_empty():
		return R.END
	return ask(f, f["ctl"], "select", "Choose the Arcane unit to summon by tributing %s." % name_of(mat), opts, 1, 1,
		op.get("cancellable", true), {"reveal_pile": true})


## Stance step of a summon command. The command's own stance ("Summon Attack" / "Summon Defense") is `fixed`; without
## one the unit enters in Attack stance unasked in its player's own Setup or Recovery Phase
## (SummonOps.stance_choice_open), unless `ask_stance` (an Extra Deck summon made in the prompt window, i.e. an Arcane
## Tribute).
func _stance_op(cmd: Dictionary, ask_stance: bool = false) -> Dictionary:
	var op := {"op": "pick_stance", "as": "stance", "cancellable": true, "slot": "$slot"}
	if String(cmd.get("stance", "")) in ["atk", "def"]:
		op["fixed"] = String(cmd["stance"])
	elif ask_stance:
		op["ask"] = true
	return op


## "" when a summon command `cmd` of unit `uid` may use its stance; a unit that cannot be in Defense stance
## (no_defense) is refused "def". Asked only once the card is known to be the player's own.
func _summon_stance_check(uid: int, cmd: Dictionary) -> String:
	if String(cmd.get("stance", "")) == "def" and has_flag_raw(uid, "no_defense"):
		return SUMMON_NO_DEFENSE
	return ""


## Whether unit `uid` may change stance manually now. Always in the Setup Phase; in the Recovery Phase only a unit
## summoned in this Recovery Phase, which entered without a choice, so its controller can still pick its initial
## stance.
func can_change_stance(uid: int) -> bool:
	if phase == PHASE_MAIN1:
		return true
	var inst: Dictionary = cards[uid]
	return phase == PHASE_MAIN2 and inst["summoned_turn"] == turn and String(inst.get("summoned_phase", "")) == PHASE_MAIN2


## Splits an effect's ops into its leading target/mode choices (made cancellable, so they can be chosen before any
## cost is paid) and the rest. A lead mode only records the choice; its option ops apply (via `mode_apply`) where the
## rest begins, i.e. after the cost, the response window and the negation check.
func _lead_choices(ops: Array) -> Array:
	var lead := []
	var applies := []
	var i := 0
	# A Type declaration leads too (Chaos Witch / Waang can cancel it), and so does a zone pick (Hypnotise's zone,
	# chosen like a summon's before paying).
	while i < ops.size() and ops[i]["op"] in ["choose", "mode", "declare_type", "pick_slot"] and not ops[i].get("random", false):
		if reveals_opp_pile(ops[i]):
			break   # no free look at the opponent's hidden pile
		var opt_op: Dictionary = ops[i].duplicate()
		opt_op["cancellable"] = true
		if opt_op["op"] == "mode":
			opt_op["defer"] = "_mode%d" % i
			applies.append({"op": "mode_apply", "key": opt_op["defer"], "options": opt_op["options"]})
		lead.append(opt_op)
		i += 1
	return [lead, applies + ops.slice(i)]


## True for a choice that shows its own chooser cards of the opponent's hidden pile (Spent, Hand, Draw, Exhaust, Extra
## Deck): Into the Void (101), Kingpin of the Marked Claw (218). Such a choice never leads an activation
## (_lead_choices), so it cannot be cancelled after a free look: it is asked after the cost is paid and the response
## window. A pick the opponent makes from their own pile (`chooser` "opp", Yamata) reveals nothing and is not one.
static func reveals_opp_pile(op: Dictionary) -> bool:
	if String(op.get("op", "")) != "choose" or op.get("random", false) or String(op.get("chooser", "self")) != "self":
		return false
	var sel: Dictionary = op.get("sel", {})
	return String(sel.get("side", "any")) in ["opp", "any"] and String(sel.get("kind", "unit")) in PILE_KINDS


## A set Spell turns face up when its activation is committed (after any target choice).
func _op_flip_set_spell(f: Dictionary, _op: Dictionary) -> int:
	f["committed"] = true
	cards[f["src"]]["face_up"] = true
	add_log("%s activates set Spell %s." % [pname(f["ctl"]), name_of(f["src"])])
	add_fx({"k": "spotlight", "p": f["ctl"], "id": d(f["src"])["id"], "how": "activate", "at": fx_pos(f["src"])})
	emit("spell_activated", {"player": f["ctl"], "card": f["src"]})
	return R.CONT


## The ops of Spell `uid` once its lead choices are made: it leaves the Hand, the response window and the negation check,
## then `body` (the rest of its effect, _lead_choices), its Replay, its play-time upgrades, and the used card's pile.
func _spell_ops(uid: int, body: Array) -> Array:
	var p: int = cards[uid]["owner"]
	var ops := [{"op": "to_limbo"},
		{"op": "window", "event": {"name": "activate", "player": p, "card": uid, "text": "%s casts %s" % [pname(p), name_of(uid)]}},
		{"op": "check_negated"}]
	ops += body
	ops += replay_op(uid, script_of(uid)["spell"])
	ops.append({"op": "upgrades", "target": uid, "p": p})
	ops.append({"op": "finish_card", "target": "self"})
	return ops


# ---------------------------------------------------------------- command ops

func _op_pay(f: Dictionary, _op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	var cost := current_cost(uid)
	if cost > players[f["ctl"]]["ap"]:
		add_log("Not enough AP; action fails.")
		return R.END
	players[f["ctl"]]["ap"] -= cost
	note("play", {"uid": uid, "p": f["ctl"], "ap": cost, "set": f["ops"].any(func(o): return o["op"] == "set_card")})
	add_log("%s pays %d AP (AP %d)." % [pname(f["ctl"]), cost, players[f["ctl"]]["ap"]])
	return R.CONT


## A cast Spell leaves the Hand while resolving.
func _op_to_limbo(f: Dictionary, _op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	if cards[uid]["zone"] == "hand":
		_remove_from_zone(uid)
		cards[uid]["zone"] = "limbo"
		add_log("%s casts %s." % [pname(f["ctl"]), name_of(uid)])
		add_fx({"k": "spotlight", "p": f["ctl"], "id": d(uid)["id"], "how": "cast"})   # the Spell is public now
		emit("spell_activated", {"player": f["ctl"], "card": uid})
	return R.CONT


## A negation cancels the effect only. A card that would have gone to Spent had its effect not been negated (a cast
## Spell, a set Spell activated) still goes there, as a used card (or to Exhaust if it says so); a card that would
## have stayed (a Unit or a Power: an ability, a Power being played) stays on the Field. AP already paid is not
## refunded.
func _op_check_negated(f: Dictionary, _op: Dictionary) -> int:
	note("activation", {"frame": f})
	if f["negated"]:
		add_log("%s was negated." % f["label"])
		var uid: int = f["src"]
		fizzle_fx(uid, "negated", int(f["ctl"]))   # on the card, before a used one leaves
		if cards.has(uid) and (cards[uid]["zone"] == "limbo" or (cards[uid]["zone"] == "backrow" and category(uid) in ["spell", "trap"])):
			_finish_used_card(uid)
		return R.END
	emit("effect_activated", {"player": f["ctl"], "card": f["src"], "ability": bool(f.get("is_ability", false))})
	return R.CONT


func _op_ability_cost(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	var ab: Dictionary = script_of(uid)["abilities"][op["idx"]]
	if ab.get("opt", false):
		cards[uid]["opt"][op["idx"]] = turn
	var cost: Dictionary = ab.get("cost", {})
	if cost.get("ap", 0) > 0:
		players[f["ctl"]]["ap"] -= cost["ap"]
		add_log("%s loses %d AP (AP %d)." % [pname(f["ctl"]), cost["ap"], players[f["ctl"]]["ap"]])
	if cost.get("hp", 0) > 0:
		if change_hp(f["ctl"], -cost["hp"], " (cost of %s)" % name_of(uid)):
			return R.END
	add_log("%s activates %s: %s." % [pname(f["ctl"]), name_of(uid), ab.get("label", "ability")])
	if not fx_pos(uid).is_empty():
		add_fx({"k": "trigger", "at": fx_pos(uid)})
	return R.CONT


## Negates the activation that opened the current response window.
func _op_negate(f: Dictionary, _op: Dictionary) -> int:
	for i in range(stack.size() - 1, -1, -1):
		var other: Dictionary = stack[i]
		if other != f and other["src"] == f["event"].get("card", -2) and other["label"] != "response window":
			other["negated"] = true
			break
	return R.CONT


## Which unit the plate's Sacrifice Unit button sacrifices: a cancellable pick among the units that may be sacrificed
## now. The pick becomes the frame's card.
func _op_sacrifice_pick(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["src"] = int(ans[0])
		f["label"] = "the sacrifice of " + name_of(f["src"])
		return R.CONT
	var opts := []
	for u in sacrificable_units(f["ctl"]):
		opts.append(card_option(u))
	if opts.is_empty():
		return R.END
	return ask(f, f["ctl"], "select", SACRIFICE_PICK_PROMPT, opts, 1, 1, op.get("cancellable", true))


## The last word before a sacrifice from the plate button (a sacrifice cannot be undone): "Sacrifice" goes on; Cancel
## (or Esc) ends it and nothing happens.
func _op_sacrifice_confirm(f: Dictionary, _op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		if int(ans[0]) == 1:
			return R.CONT
		add_log("", {f["ctl"]: "Cancelled %s." % f["label"]})
		return R.END
	return ask(f, f["ctl"], "confirm", "Sacrifice %s for +1 AP?" % name_of(f["src"]),
		[{"v": 1, "label": SACRIFICE_YES}], 1, 1, true)


func _op_sacrifice(f: Dictionary, _op: Dictionary) -> int:
	var uid: int = f["src"]
	var p: int = f["ctl"]
	if not unit_on_field(uid) or cannot_be_tributed(uid):
		return R.END   # a unit that cannot be Sacrificed never is
	var label := name_of(uid)
	# Presentation of the sacrifice (a public unit consumed into AP), taken before it leaves the field.
	var sfx := {"k": "sacrifice", "p": p, "at": fx_pos(uid), "id": d(uid)["id"], "stance": String(cards[uid].get("stance", "atk")),
		"dest": "exhaust" if has_flag_raw(uid, "exhaust_on_spent") else "spent"}
	var snap := _leave_field(uid, "spent")
	add_log("%s sacrifices %s." % [pname(p), label])
	add_fx(sfx)
	change_ap(p, 1, " (sacrifice)")
	emit("sacrificed", {"self": uid, "ctl": p, "player": p, "snapshot": snap, "debilitated": snap["st"].get("debilitate", 0) > 0})
	emit("tribute_or_sacrifice", {"self": uid, "ctl": p, "player": p, "debilitated": snap["st"].get("debilitate", 0) > 0})
	# The sacrificed unit's last zone, Type and Race as it left the Field (Phoenix Golem).
	emit("any_sacrificed", {"unit": uid, "ctl": p, "player": p, "orig_slot": snap["slot"],
		"type": String(snap.get("type_now", "")), "race": String(snap.get("race_now", ""))})
	return R.CONT


## Independent deep copy of the whole match state, for look-ahead (the bot opponent tries moves
## on a copy and scores the result). The copy has no log history and emits nothing anyone hears.
func clone_for_sim() -> MatchEngine:
	var m := MatchEngine.new()
	m.dev_commands = false
	m.cards = cards.duplicate(true)
	m.players = players.duplicate(true)
	m.turn = turn
	m.active = active
	m.phase = phase
	m.winner = winner
	m.rng.seed = rng.seed
	m.rng.state = rng.state
	m.config = config.duplicate(true)
	m.reversal_turn = reversal_turn
	m.reversal_count = reversal_count
	m.swap_turn = swap_turn
	m.swap_count = swap_count
	m.swapped = swapped.duplicate()
	m._next_log_seq = _next_log_seq
	m._declarations = _declarations
	m.stack = stack.duplicate(true)
	m.trigger_queue = trigger_queue.duplicate(true)
	m.window_queue = window_queue.duplicate(true)
	m.pending = pending.duplicate(true)
	m._next_choice_id = _next_choice_id
	m.first_turn_player = first_turn_player
	m.command_count = command_count
	m.dome_seq = dome_seq
	m.seen = [seen[0].duplicate(), seen[1].duplicate()]
	m.seen_ever = [seen_ever[0].duplicate(), seen_ever[1].duplicate()]
	m.track_seen = false
	return m
