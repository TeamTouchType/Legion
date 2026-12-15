class_name MatchEngine
extends SummonOps
## The single authority for one game: validates player commands, resolves turns,
## combat and summons, and produces redacted per-player views.
##
## Usage: var m = MatchEngine.new(); m.setup(decks, first_player, seed, config)
## then m.submit(player, command) -> "" or error, and m.view_for(player).

signal changed

## Refusal of a summon command asking for Defense stance (B3).
const SUMMON_ATTACK_ONLY := "Units summoned in your Setup or Recovery Phase enter in Attack stance; change stance afterwards."
## F8 (owner, 7 Dec 2026): a summon command's "def" for a unit that cannot be in Defense stance (Mumen's Bounty).
const SUMMON_NO_DEFENSE := "This unit cannot be in Defense stance."
## Refusal of a manual stance change outside its timing (B3).
## FB-14 (owner, 3 Dec 2026): Unit and Power abilities are not used in the Battle Phase.
const NO_ABILITY_IN_BATTLE := "Unit and Power effects cannot be used in the Battle Phase."
const STANCE_PHASE_ONLY := "Stance can only be changed in the Setup Phase, or in the Recovery Phase by a unit summoned in it."
## J25 (owner feedback 2026-10-22): refusal of a manual stance change by a Paralysed unit. A stance
## change forced by a card effect (EffectOps._op_stance) is not prevented.
const PARALYSED_STANCE := "Paralysed units cannot change stance."
## A summon refused only because every unit zone is taken (owner, 9 Dec 2026, batch 4: the summon shows this instead
## of failing silently; GameActionRow shows it as a disabled button).
const NO_FREE_UNIT_ZONE := "No free unit zone."
## J11 (owner feedback 2026-10-22): the plate button's sacrifice confirmation: this answer goes on,
## Cancel (or Esc) keeps the unit. And the pick's prompt.
const SACRIFICE_YES := "Sacrifice"
const SACRIFICE_PICK_PROMPT := "Choose a unit to sacrifice."
## 2026-11-18: refusal of the sacrifice of a unit that "cannot be Tributed or Sacrificed" (EffectEngine.cannot_be_tributed).
const NO_TRIBUTE_SACRIFICE := "This unit cannot be Tributed or Sacrificed."


var first_turn_player: int = 0
var command_count: int = 0
## Owner, 10 Dec 2026 (b #5): the dev window's commands (DevCommands) are accepted; only in the developer build, and
## Series turns it off for a network series. Never copied into a look-ahead (clone_for_sim).
var dev_commands: bool = DevMode.enabled()


# ---------------------------------------------------------------- setup

## decks: [Array of card ids, Array of card ids]. Extra-deck ids go to the Extra Deck.
## cfg["upgrades"] (rewards v2, design/quick-specs/rewards-v2-upgrades.md): [Array, Array] parallel to
## the decks, each entry the upgrade keys of that deck copy (Series.deck_upgrades); optional.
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
		# Card collection (10 Dec 2026): seat p's card looks (finish / alt art / border) by card id, cfg "looks".
		var looks: Dictionary = (cfg["looks"][p] if cfg.get("looks") is Array and p < (cfg["looks"] as Array).size()
			and cfg["looks"][p] is Dictionary else {})
		var nth := {}
		# L23: a transformation-only form never starts a game as its own card (an older saved deck or
		# series may list one): it is its base card, which can transform into it.
		# 2026-11-10: a disabled card (CardDB.DISABLED) is left out: the deck plays without it.
		# (Filtered here by index, not with CardDB.playable_deck, so each copy keeps its own upgrades.)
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
			players[p]["max_hp"] = int(cfg.get("max_hp", cfg["start_hp"]))   # #12: never healed above it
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


## Rewards v2: seat p's per-copy upgrade lists from setup config `upgrades` (empty when absent).
static func _deck_upgrades_cfg(cfg: Dictionary, p: int) -> Array:
	var all_ups = cfg.get("upgrades", [])
	if all_ups is Array and p < all_ups.size() and all_ups[p] is Array:
		return all_ups[p]
	return []


## Rewards v2, Innate: after the shuffle, seat p's Innate cards (`uids`, in deck order) go on top of
## its Draw pile before the opening hand, the first of them on the very top (the top of Draw is the end
## of the array), and the stamp is used. Never an Extra Deck card (the caller only lists Draw cards).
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
	# P-07: reset AP to base, then delayed modifiers, then draw, then start-of-turn effects.
	var ap := BASE_AP
	var notes := []
	for m in players[p]["ap_next"]:
		ap += m["n"]
		notes.append("%+d %s" % [m["n"], m["src"]])
	players[p]["ap_next"] = []
	# 2026-11-10: "Your base AP increases by +1 AP" (was +1 with a card in Exhaust). A base change, so
	# copies do not stack: +1 while any is in play.
	if player_has_flag(p, "abyss_ap"):
		ap += 1
		notes.append("+1 Mark of Desire")
	# 2026-11-24 Shameful Regret (232, the Power Obsessive Gratification 229 becomes): "You start a turn with -1 AP",
	# only while it is on the Field (lead ruling); each copy counts.
	var regret := count_flag(p, "shameful_regret")
	if regret > 0:
		ap -= regret
		notes.append("-%d Shameful Regret" % regret)
	players[p]["ap"] = maxi(ap, 0)
	# Display-only bookkeeping (F02-06): the turn's starting allowance and the most AP held.
	players[p]["ap_start"] = players[p]["ap"]
	players[p]["ap_peak"] = players[p]["ap"]
	add_log("%s AP is set to %d%s." % [possessive(pname(p)), players[p]["ap"], (" (" + ", ".join(notes) + ")") if notes else ""])
	# Options (2026-10-18) draws with the start-of-turn effects below, not as part of this draw.
	draw_cards(p, BASE_DRAW)
	# Medic heals at the start of its controller's turn, then decrements.
	for u in field_units(p):
		var m := status_count(u, "medic")
		if m > 0:
			status_fx(u, "status_tick", "medic", m)   # L8
			if change_hp(p, m, " (Medic on %s)" % name_of(u)):
				return
			decrement_status(u, "medic")
	# 2026-12-09 status sheet, Retain: "At the start of your turn: reduce Retain by 1." (was: a stack consumed each
	# time it prevented a discard). Every card in its owner's Hand with Retain loses one, after the turn's draw.
	for u in players[p]["hand"]:
		if status_count(u, "retain") > 0:
			decrement_status(u, "retain")
			add_log("", {p: "%s: Retain -1 (now %d)." % [name_of(u), status_count(u, "retain")]})
	for item in players[p]["delayed"]:
		var du: int = item["uid"]
		if cards[du]["zone"] == "spent":
			push_frame(make_frame(du, p, [{"op": "summon", "target": du, "place": "orig", "stance": "choose"}], "%s returns" % name_of(du)))
	players[p]["delayed"] = []
	# 2026-11-24 (Instant Gratification, 228): effects "at the start of your next turn" (SpecialOps._op_delay).
	var later: Array = players[p].get("delayed_ops", [])
	players[p]["delayed_ops"] = []
	for i in range(later.size() - 1, -1, -1):
		push_frame(make_frame(int(later[i]["src"]), p, later[i]["ops"], String(later[i]["label"])))
	# L23: Transform prompts come first among the start-of-turn effects, one per transformable unit in Field
	# order; the "at the start of your turn" effects follow (start_turn_effects), and a unit that just
	# transformed skips them this turn (its new form's first fire next turn). 2026-11-10: only the cards
	# whose Transform condition is "at the start of your turn" are asked here (`transform_at_start`); the
	# others Transform through their on-card Transform action while their condition holds.
	var transformers := field_units(p).filter(func(u): return can_transform(u) and script_of(u).get("transform_at_start", false))
	if transformers.is_empty():
		emit("start_turn", {"player": p})
	else:
		push_frame(make_frame(-1, p, [{"op": "start_turn_effects"}], "start of turn"))
		for i in range(transformers.size() - 1, -1, -1):
			push_frame(make_frame(transformers[i], p, [{"op": "transform_offer"}], "Transform %s" % name_of(transformers[i])))
	run()


## 2026-11-10: why a Transform action is refused outside the Setup and Recovery Phases.
const TRANSFORM_MAIN_ONLY := "Transforming is a Summon: only in your Setup or Recovery Phase."


## L23: the two answers of a Transform prompt (the bot always takes TRANSFORM_YES).
const TRANSFORM_YES := "Transform"
const TRANSFORM_SKIP := "Skip"


## L23 (owner feedback 2026-11-05, confirmed rules): "Transform <card> into <next>?" for the frame's unit,
## at the start of its controller's turn: free (no AP), Transform or Skip. Asked only while the unit can
## still transform. 2026-11-10 (owner): a transformation is a Summon: the new form's On Summon effects fire,
## then the summon-response window opens (SpecialOps.summon_tail). It is not an effect activation.
func _op_transform_offer(f: Dictionary, op: Dictionary) -> int:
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
		# 2026-12-09 batch 4: several versions to choose from: one answer per version, then Skip.
		var vopts := []
		for t in choices:
			vopts.append({"v": t, "label": "%s %s" % [TRANSFORM_YES, String(CardDB.get_def(t)["name"])]})
		vopts.append({"v": 0, "label": TRANSFORM_SKIP})
		return ask(f, f["ctl"], "transform", "Transform %s?" % name_of(uid), vopts, 1, 1, false)
	var to: int = choices[0]
	return ask(f, f["ctl"], "transform", "Transform %s into %s?" % [name_of(uid), String(CardDB.get_def(to)["name"])],
		[{"v": 1, "label": TRANSFORM_YES}, {"v": 0, "label": TRANSFORM_SKIP}], 1, 1, false, {"transform_to": to})


## 2026-11-10 (owner): the on-card Transform action of a unit whose Transform condition is a state ("If this
## Unit has Burn applied and ATK is more than Base", "If you Control ..."), usable whenever it holds in
## its controller's Setup or Recovery Phase (a transformation is a Summon, and nothing is summoned in the
## Battle Phase or the opponent's turn). Free, not once per turn, no activation window. `then`: what
## the Transform text does after transforming (Divine Serpent - Soul exhausts the other three), before the
## new form's On Summon effects and the summon-response window.
## 2026-12-09 batch 4 (Domain Tesseract bases): a card with several versions transforms into one whose condition
## holds now (transform_choices): with one it is that one, with more the player picks (cancellable, nothing paid yet).
## A Power's transformation is not a Summon: no On Summon effects and no summon-response window.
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


## L23: the start-of-turn triggers after the Transform prompts. A unit that transformed this turn does not
## fire its new form's "at the start of your turn" effects until its controller's next turn.
func _op_start_turn_effects(f: Dictionary, op: Dictionary) -> int:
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
				phase = PHASE_MAIN2           # 2026-11-24 Instant Gratification (228)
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


# P-08: end-turn triggers, then status decrements, then discard.
func _op_end_turn_statuses(f: Dictionary, op: Dictionary) -> int:
	var p := active
	for u in field_units(p):
		var po := status_count(u, "poison")
		if po > 0:
			status_fx(u, "status_tick", "poison", po)   # L8
			if change_hp(p, -po, " (Poison on %s)" % name_of(u)):
				return R.END
			decrement_status(u, "poison")
		for s in ["paralyse", "debilitate"]:
			if status_count(u, s) > 0:
				decrement_status(u, s)
				add_log("%s: %s -1 (now %d)." % [name_of(u), CardDB.status_name(s), status_count(u, s)])
	return R.CONT


func _op_discard_hand(f: Dictionary, op: Dictionary) -> int:
	var p := active
	var kept := 0
	var discarded := 0
	for u in players[p]["hand"].duplicate():
		# 2026-12-09 status sheet: "This card is not discarded at the end of your turn." Retain is not reduced here
		# any more; it decays at the start of its owner's turn (_start_turn).
		if status_count(u, "retain") > 0:
			kept += 1
			add_log("%s retains a card." % pname(p), {p: "You retain %s." % name_of(u)})
		else:
			move_to_pile(u, "spent")
			cards[u]["st"] = {}
			discarded += 1
	if discarded > 0:
		add_log("%s discards %d card%s to Spent." % [pname(p), discarded, "" if discarded == 1 else "s"])
		add_fx({"k": "discard", "p": p, "n": discarded})
	return R.CONT


func _op_next_turn(f: Dictionary, op: Dictionary) -> int:
	var p := active
	# Expire turn-limited effects.
	for u in cards:
		var inst: Dictionary = cards[u]
		inst["mods"] = inst["mods"].filter(func(m): return m["until"] != "turn")
	swapped = {}
	for u in cards:
		for m in cards[u]["mods"]:
			m.erase("pre_swap")
	# D13: "Skip for the rest of this turn" ends with the turn.
	for pl in players:
		pl["trap_pass_turn"] = -1
	# Return temporarily controlled units.
	for u in all_field_units():
		if cards[u]["control_until"] == turn:
			_return_control(u)
	# 2026-11-18 A Great Heist: a Power controlled until the end of this turn goes back.
	for u in power_cards(0) + power_cards(1):
		if cards[u]["control_until"] == turn:
			_return_power(u)
	stack.erase(f)
	_start_turn(opp(p))
	return R.WAIT if not pending.is_empty() else R.STAY


## 2026-11-18 (A Great Heist): Power `u`, controlled until the end of this turn, returns to its owner's
## control in the Power zone it came from (else their first free Power zone; with none free it goes to
## their Spent).
func _return_power(u: int) -> void:
	var inst: Dictionary = cards[u]
	var owner: int = inst["owner"]
	inst["control_until"] = -1
	var home: int = inst.get("control_slot", -1)
	inst.erase("control_slot")
	var from := fx_pos(u)
	if home == -1 or players[owner]["powers"][home] != -1:
		var free := free_power_slots(owner)
		home = free[0] if not free.is_empty() else -1
	if home == -1:
		add_log("%s cannot return (no free Power zone) and is sent to Spent." % name_of(u))
		_leave_field(u, "spent", "control")
		add_fx({"k": "control", "from": from, "to": {}, "p": owner, "id": d(u)["id"], "back": true, "dest": "spent"})
		return
	players[inst["ctl"]]["powers"][inst["slot"]] = -1
	inst["ctl"] = owner
	inst["slot"] = home
	players[owner]["powers"][home] = u
	add_log("%s returns to %s control." % [name_of(u), possessive(pname(owner))])
	add_fx({"k": "control", "from": from, "to": fx_pos(u), "p": owner, "id": d(u)["id"], "back": true, "dest": "power"})


func _return_control(u: int) -> void:

	var inst: Dictionary = cards[u]
	var owner: int = inst["owner"]
	inst["control_until"] = -1
	var home: int = inst.get("control_slot", -1)
	inst.erase("control_slot")
	# L9: presentation event {"k": "control", "from", "to" ({} when it goes to Spent), "p": owner, "id",
	# "back": true, "dest": "unit" | "spent"}.
	var from := fx_pos(u)
	if home == -1 or players[owner]["units"][home] != -1:
		add_log("%s cannot return to its zone (now occupied) and is sent to Spent." % name_of(u))
		var cfx := {"k": "control", "from": from, "to": {}, "p": owner, "id": d(u)["id"], "back": true, "dest": "spent"}
		_leave_field(u, "spent", "control")
		add_fx(cfx)
		return
	players[inst["ctl"]]["units"][inst["slot"]] = -1
	inst["ctl"] = owner
	inst["slot"] = home
	players[owner]["units"][home] = u
	add_log("%s returns to %s control." % [name_of(u), possessive(pname(owner))])
	add_fx({"k": "control", "from": from, "to": fx_pos(u), "p": owner, "id": d(u)["id"], "back": true, "dest": "unit"})


# ---------------------------------------------------------------- commands

## Validates and executes a player command. Returns "" or an error message.
func submit(p: int, cmd: Dictionary) -> String:
	if winner != -1:
		return "The game is over."
	var t: String = cmd.get("t", "")
	if t == "choose":
		var values := _int_array(cmd.get("values", []))
		if cmd.has("indices"):
			# Clients answer by option index so hidden uids never leave the authority.
			if pending.is_empty() or pending["id"] != int(cmd.get("id", -1)):
				return "No such pending choice."
			values = []
			for i in _int_array(cmd["indices"]):
				if i < 0 or i >= pending["options"].size():
					return "Invalid option."
				values.append(pending["options"][i]["v"])
		var e := answer_choice(p, int(cmd.get("id", -1)), values)
		if e == "":
			_after_command()
		return e
	if t == "cancel":
		var e2 := cancel_choice(p, int(cmd.get("id", -1)))
		if e2 == "":
			_after_command()
		return e2
	if t == "trap_prompts":
		# J6: a seat's own setting, allowed at any time (also during the opponent's turn or a
		# pending choice); never logged, so the opponent does not learn it.
		var e3 := set_trap_prompts(p, String(cmd.get("mode", "")))
		if e3 == "":
			_after_command()
		return e3
	if DevCommands.is_dev(cmd):
		var e4 := DevCommands.apply(self, p, cmd)   # b #5: direct edits, no effects or windows; any seat, any time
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


func _int_array(a) -> Array:
	var out := []
	if a is Array:
		for v in a:
			out.append(int(v))
	return out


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
	var uid: int = int(cmd.get("uid", -1))
	if not cards.has(uid):
		return "Unknown card."
	var inst: Dictionary = cards[uid]
	var main := phase in [PHASE_MAIN1, PHASE_MAIN2]
	var own_turn_phase := phase in [PHASE_MAIN1, PHASE_BATTLE, PHASE_MAIN2]
	var df := d(uid)
	# B3 (owner feedback 2026-10-20): a summon from a command happens in the player's own Setup
	# or Recovery Phase, so the unit always enters in Attack stance (no choice); the player changes
	# stance afterwards. An explicit "atk" is still accepted from older clients; "def" is refused
	# whatever the card, so the reply reveals nothing about it (QA-F02-03).
	# F8 (owner, 7 Dec 2026): "Summon Attack" / "Summon Defense": a summon, Arcane or Spirit summon command
	# may now name "def" too. A unit that cannot be in Defense stance is refused only after the card was found
	# in the player's own Hand / Extra Deck (_summon_stance_check), so a probe of a hidden card learns nothing.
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
			if _summon_blocked_by_type(p, unit_type(uid)): return "Your opponent's Bahatia prevents summoning %s units." % unit_type(uid)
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
			# User rule 2026-10-16: nothing is played from the Hand in the Battle Phase; only cards
			# already on the Field (set Spells, abilities, Traps) act there.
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
			# Owner, 18 Nov: no Spells in the Battle Phase, set ones included.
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
			# Owner 3 Dec 2026 (design/owner-feedback-2026-12-03.md FB-14): no Unit or Power effect is
			# activated in the Battle Phase (Spells and Powers are already not played there). Traps still
			# respond and triggered effects (On Summon, On Leave, battle triggers) still resolve.
			# (A Transform action is a Summon, refused outside the Setup / Recovery Phase as such, below.)
			if is_debilitated(uid): return "Debilitated: effects suppressed."
			var abs: Array = script_of(uid).get("abilities", [])
			var idx: int = int(cmd.get("idx", 0))
			if idx < 0 or idx >= abs.size(): return "No such ability."
			if phase == PHASE_BATTLE and not abs[idx].get("transform", false): return NO_ABILITY_IN_BATTLE
			if abs[idx].get("transform", false):
				if not main: return TRANSFORM_MAIN_ONLY
				if not can_transform(uid): return "This unit cannot Transform." if inst["zone"] == "unit" else "This card cannot Transform."
			elif inst["zone"] == "unit":
				# Domain Tesseract - Race, Beast line: "Both players cannot activate Unit Effects." (A Transform is a Summon.)
				var why_db := domain_lock_reason(p, "unit_effects")
				if why_db != "": return why_db
			elif inst["zone"] == "power":
				# Domain Tesseract - Race, Dragon line: "Both players cannot activate Powers." Owner, 10 Dec 2026: "anything
				# that says it stops 'activating powers' that includes setting them to the field AND their effect" (a card
				# that stops "activating a Power Effect" only stops the effect).
				var why_dpa := domain_lock_reason(p, "powers")
				if why_dpa != "": return why_dpa
			return _ability_check(p, uid, idx, abs[idx])
		"stance":
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			if status_count(uid, "paralyse") > 0: return PARALYSED_STANCE
			if not can_change_stance(uid): return STANCE_PHASE_ONLY
			if has_flag(uid, "no_defense") and inst["stance"] == "atk": return "This unit cannot be in Defense stance."
			if inst["stance"] == "def" and attack_stance_locked(uid): return "%s cannot be in Attack stance while it is protected by a Dragon." % name_of(uid)
			return ""
		"attack":
			return _attack_check(p, uid, String(cmd.get("mode", "")))
		"sacrifice":
			return sacrifice_check(p, uid)
		"move":
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			if not main: return "Nimble moves are only allowed in the Setup or Recovery Phase."
			if status_count(uid, "nimble") <= 0: return "Requires Nimble."
			if status_count(uid, "paralyse") > 0: return "Paralysed units cannot move."
			if has_flag(uid, "cant_move"): return "This unit cannot move zone."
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
			# F03-04: some Spent units' current costs must total exactly the requirement.
			if t == "spirit" and not spirit_payable(p, int(extra_cost(uid))): return "No Spent units' current costs total exactly %d." % int(extra_cost(uid))
			return ""
		"arcane_tribute":
			# Owner feedback 2026-10-18: the Arcane summon started from the unit with the Runes;
			# "target" is the Arcane unit in the Extra Deck it is tributed for. J14 (2026-10-22):
			# without a target the player then picks the Arcane unit (arcane_pick).
			if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
			if int(cmd.get("target", -1)) == -1:
				if not arcane_tribute_targets(p, uid).is_empty(): return ""
				for rr in players[p]["extra"]:
					if category(rr) == "arcane" and _extra_timing_check(p, rr) != "": return _extra_timing_check(p, rr)
				return "This unit does not have enough Runes for an Arcane unit in your Extra Deck."
			var r: int = int(cmd.get("target", -1))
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
	if _summon_blocked_by_type(p, unit_type(uid)): return "Your opponent's Bahatia prevents summoning %s units." % unit_type(uid)
	# 2026-12-09 batch 4: Domain Tesseract - Type, Water line stops Summons; - Race's Monster line stops Tributes, and every
	# Arcane and Spirit Summon Tributes.
	for lock in ["summon", "tribute"]:
		var why := domain_lock_reason(p, lock)
		if why != "": return why
	return ""


## J14 (owner feedback 2026-10-22): the Arcane units in player p's Extra Deck that unit `mat` could be
## tributed for right now (enough Runes, summon timing and Type locks allow), in Extra Deck order.
func arcane_tribute_targets(p: int, mat: int) -> Array:
	var out := []
	if not cards.has(mat) or cards[mat]["ctl"] != p or cards[mat]["zone"] != "unit":
		return out
	for r in players[p]["extra"]:
		if category(r) == "arcane" and _extra_timing_check(p, r) == "" and mat in _arcane_materials(p, r):
			out.append(r)
	return out


## Why player p may not sacrifice unit `uid` now ("" when they may): their own unit on the Field, in
## the Setup or Recovery Phase (P-21), not summoned this turn, not Debilitated, not borrowed.
## Turn, pending and stack checks are the caller's (validate).
func sacrifice_check(p: int, uid: int) -> String:
	var inst: Dictionary = cards[uid]
	if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
	if not (phase in [PHASE_MAIN1, PHASE_MAIN2]): return "Sacrifice is only allowed in the Setup or Recovery Phase (proposal P-21)."
	if cannot_be_tributed(uid): return NO_TRIBUTE_SACRIFICE
	if inst["summoned_turn"] == turn: return "A unit summoned this turn cannot be sacrificed."
	if is_debilitated(uid): return "Debilitated units cannot be sacrificed."
	if inst["control_until"] != -1: return "A temporarily controlled unit cannot be sacrificed."
	return ""


## J11 (owner feedback 2026-10-22): the units player p could sacrifice now, in Field order.
func sacrificable_units(p: int) -> Array:
	return field_units(p).filter(func(u): return sacrifice_check(p, u) == "")


## J11: why the plate's "Sacrifice Unit" button cannot start a sacrifice now ("" when it can): no
## unit on the Field, the phase, or the one reason every unit shares (else a general reason).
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


func _summon_blocked_by_type(p: int, t: String) -> bool:
	return type_summon_locked(p, t)   # Bahatia (141), GameCore


func _spell_target_check(p: int, uid: int) -> String:
	var entry := script_of(uid)
	if entry.is_empty() or not entry.has("spell"):
		return "This card's effect is not implemented yet."
	var f := make_frame(uid, p, [], "")
	for op in entry["spell"]:
		if op["op"] == "draw":
			break                             # a later choice may pick the drawn card
		if op["op"] == "near_self":
			_op_near_self(f, op)              # its list feeds the choice that follows
		if op["op"] == "choose" and not op.get("optional", false):
			if select(f, op["sel"]).is_empty():
				return "No legal target."
			break
		if op["op"] == "require" and op.has("cond") and not eval_cond(f, op["cond"]):
			return "Condition not met."
	# 2026-11-24 (Taunt, 231): `spell_cond`: a condition on the whole board the Spell needs (e.g. a target for a
	# second, later choice), checked like its first target.
	if entry.has("spell_cond") and not eval_cond(f, entry["spell_cond"]):
		return String(entry.get("spell_cond_msg", "No legal target."))
	if column_summon_blocked(f, entry["spell"]):
		return "No free zone in this column."
	# Hypnotise needs a zone on your side to put the unit in (ruling 2026-10-16).
	for op in entry["spell"]:
		if op["op"] == "take_control" and free_unit_slots(p).is_empty():
			return "No free zone on your side."
	# A Fusion Spell (Fusion Ceremony) needs a Fusion unit it could actually summon.
	for op in entry["spell"]:
		if op["op"] == "fusion" and extra_summons_locked():
			return NO_EXTRA_IN_BATTLE
		if op["op"] == "fusion" and fusion_candidates(p, op["sources"]).is_empty():
			return "No Fusion unit can be summoned."
	return ""


## F03-08: the Fusion methods player p can activate right now that have a summonable Fusion
## unit. One entry per method: {"t": "cast" | "activate_set" | "ability", "uid": method card,
## "idx": ability index (abilities only), "targets": [Fusion units in p's Extra Deck]}.
## Legality is the activation's own: validate() (timing, phase, AP, once-per-turn, Debilitate,
## pending choices / resolving effects) and the same fusion_candidates() the summon uses
## (distinct current-stat materials, zone after Field materials leave; Debilitated materials count since 8 Dec 2026).
func fusion_methods(p: int) -> Array:
	var cmds := []
	for u in players[p]["hand"]:
		if category(u) == "spell":
			cmds.append({"t": "cast", "uid": u})
	for u in backrow_cards(p):
		if category(u) == "spell":
			cmds.append({"t": "activate_set", "uid": u})
	for u in field_units(p) + power_cards(p):
		var abs: Array = script_of(u).get("abilities", [])
		for i in abs.size():
			cmds.append({"t": "ability", "uid": u, "idx": i})
	var out := []
	for c in cmds:
		var ops: Array = script_of(c["uid"]).get("spell", []) if c["t"] != "ability" else script_of(c["uid"])["abilities"][c["idx"]]["ops"]
		var fop := {}
		var leaves := false
		for op in ops:
			if c["t"] == "ability" and op["op"] in ["move", "destroy"] and op.get("target", "") == "self":
				leaves = true
			if op["op"] == "fusion":
				fop = op
				break
		if fop.is_empty() or validate(p, c) != "":
			continue
		var targets := _method_fusion_candidates(p, c["uid"], fop, leaves, c["t"] == "ability")
		if not targets.is_empty():
			var e: Dictionary = c.duplicate()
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
	for op in ab["ops"]:
		if op["op"] == "draw":
			break                             # "draw a card, discard a card": the draw comes first
		if op["op"] == "near_self":
			_op_near_self(f, op)              # its list feeds the choice that follows
		if op["op"] == "choose" and not op.get("optional", false):
			if select(f, op["sel"]).is_empty():
				return "No legal target."
			break
	if column_summon_blocked(f, ab["ops"]):
		return "No free zone in this column."
	# A Fusion ability needs a Fusion unit it could actually summon (the paying unit itself
	# leaves before the summon when the ability exhausts/destroys it first; `not_self`: it is never a
	# material but stays on the Field until the Fusion unit has landed).
	var leaves := false
	for op in ab["ops"]:
		if op["op"] in ["move", "destroy"] and op.get("target", "") == "self":
			leaves = true
		if op["op"] == "fusion" and extra_summons_locked():
			return NO_EXTRA_IN_BATTLE
		if op["op"] == "fusion" and _method_fusion_candidates(p, uid, op, leaves, true).is_empty():
			return "No Fusion unit can be summoned."
	return ""


## The Fusion units method card `uid`'s fusion op `fop` could summon for p. `leaves`: an ability that
## exhausts/destroys its unit before the Fusion (a cost: never a material, its zone is free);
## `not_self`: never a material, stays until the summon; `self_material` (FB-9, Void Basilisk, owner
## 3 Dec 2026): it may be a material, and leaves the Field either way (cost or Tribute).
func _method_fusion_candidates(p: int, uid: int, fop: Dictionary, leaves: bool, ability: bool) -> Array:
	if ability and fop.get("self_material", false):
		return fusion_candidates(p, fop["sources"], -1, false, uid)
	var not_self: bool = leaves or (ability and fop.get("not_self", false))
	return fusion_candidates(p, fop["sources"], uid if not_self else -1, leaves)


func _execute(p: int, cmd: Dictionary) -> void:
	var t: String = cmd["t"]
	var uid: int = int(cmd.get("uid", -1))
	match t:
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
				# "play": the Power is being played, not its effect activated (Hot Stove, 2026-10-18).
				{"op": "window", "event": {"name": "activate", "player": p, "card": uid, "play": true, "text": "%s plays Power %s" % [pname(p), name_of(uid)]}},
				{"op": "check_negated"},
				# Rewards v2: a placed Power is "played" (a negated play ended the frame above).
				# 2026-11-24 (Prophecy of FATE, 211): a Power's "On Summon/Play" effects resolve as it is played.
				{"op": "played", "target": uid},
				{"op": "upgrades", "target": uid, "p": p},
			], name_of(uid)))
		"ability":
			var idx: int = int(cmd.get("idx", 0))
			var ab: Dictionary = script_of(uid)["abilities"][idx]
			if ab.get("transform", false):
				# 2026-11-10: a Transform action is a Summon, not an effect activation (no activate window).
				push_frame(make_frame(uid, p, ab["ops"].duplicate(true), "%s: Transform" % name_of(uid)))
			else:
				_push_ability(p, uid, idx, ab)
		"stance":
			cards[uid]["stance_turn"] = turn
			_flip_stance(uid)
		"attack":
			# G07: an optional "mode" ("unit" / "direct") narrows the targets of a unit that
			# may attack directly; see BattleOps.attack_modes.
			push_frame(make_frame(uid, p, [{"op": "attack_target", "as": "target", "mode": String(cmd.get("mode", ""))}, {"op": "attack_declare"},
				{"op": "attack_window"}, {"op": "battle"}], "attack with " + name_of(uid)))
		"sacrifice":
			push_frame(make_frame(uid, p, [{"op": "sacrifice", "target": "self"}], "sacrifice " + name_of(uid)))
		"sacrifice_pick":
			# J11: the plate's Sacrifice Unit button: pick the unit, confirm, then the same sacrifice.
			push_frame(make_frame(-1, p, [{"op": "sacrifice_pick", "cancellable": true},
				{"op": "sacrifice_confirm"}, {"op": "sacrifice", "target": "self"}], "the sacrifice"))
		"move":
			push_frame(make_frame(uid, p, [{"op": "pick_slot", "zone": "adjacent", "as": "slot", "cancellable": true},
				{"op": "move_slot", "slot": "$slot", "nimble": true}], "move " + name_of(uid)))
		"arcane":
			_push_arcane(p, uid, cmd, -1)
		"arcane_tribute":
			if int(cmd.get("target", -1)) == -1:
				# J14: one "Arcane Summon" action; the Arcane unit is chosen in the card select tray.
				push_frame(make_frame(uid, p, [{"op": "arcane_pick", "mat": uid, "cancellable": true}], "Arcane summon"))
			else:
				_push_arcane(p, int(cmd["target"]), cmd, uid)
		"spirit":
			push_frame(make_frame(uid, p, [{"op": "spirit_materials", "as": "mats", "cancellable": true},
				{"op": "pick_slot", "zone": "unit", "as": "slot", "cancellable": true},
				_stance_op(cmd),
				{"op": "tribute", "target": "$mats", "to": "exhaust"},
				{"op": "place", "target": "self", "slot": "$slot", "stance": "$stance"},
				{"op": "tribute_bonus", "target": "self"}] + summon_tail(uid, p), "Spirit summon " + name_of(uid)))
	run()


## F04-22 / F07: a Fusion method's choices (Fusion unit, materials, zone, stance) lead its
## frame, cancellable, before any cost, self-destruction or response window. Empty when the
## effect has other lead choices or no Fusion. `ability`: a "move/destroy self" cost before the
## Fusion means the paying unit leaves (never a material; it frees its own zone).


## Pushes the frame of activated ability `idx` of `uid` (targets, cost, activation window, effect).
func _push_ability(p: int, uid: int, idx: int, ab: Dictionary) -> void:
		# Targets/modes first and cancellable; the cost is paid once they are confirmed.
		var split := _lead_choices(ab["ops"])
		var flead := _fusion_lead(ab["ops"], split[0], true)
		split[0] += flead
		var ops: Array = split[0] + [{"op": "ability_cost", "idx": idx}]
		# F04-22: a Fusion method's self-destruction / exhaustion placed before its Fusion is a
		# cost, paid with the AP/HP cost right after the committing stance, before the window.
		# (Since 2026-11-03 Seppuku and Void Basilisk do it after the summon, in the op's `then`.)
		if not flead.is_empty():
			while not split[1].is_empty() and split[1][0]["op"] in ["move", "destroy"] and split[1][0].get("target", "") == "self":
				ops.append(split[1].pop_front())
		ops.append({"op": "window", "event": {"name": "activate", "player": p, "card": uid, "text": "%s activates %s" % [pname(p), name_of(uid)]}})
		ops.append({"op": "check_negated"})
		ops += split[1]
		ops += replay_op(uid, ab["ops"])   # Replay (owner's CSV, 11 Dec 2026): the ability's effect once more
		var af := make_frame(uid, p, ops, "%s: %s" % [name_of(uid), ab.get("label", "ability")])
		af["is_ability"] = true   # its "effect_activated" says so (Domain Tesseract - Lightning: a Power's ability)
		push_frame(af)


func _fusion_lead(ops: Array, lead: Array, ability: bool) -> Array:
	if not lead.is_empty():
		return []
	var leaves := false
	for fo in ops:
		if ability and fo["op"] in ["move", "destroy"] and fo.get("target", "") == "self":
			leaves = true
		if fo["op"] == "fusion":
			if ability and fo.get("self_material", false):
				return [{"op": "fusion_pick", "sources": fo["sources"], "exclude_self": false, "self_material": true,
					"frees_zone": true, "cancellable": true}]
			return [{"op": "fusion_pick", "sources": fo["sources"], "exclude_self": leaves or (ability and fo.get("not_self", false)),
				"frees_zone": leaves, "cancellable": true}]
	return []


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
		{"op": "tribute_bonus", "target": "self"}] + summon_tail(uid, p)


## J14 (owner feedback 2026-10-22): an Arcane Tribute started from unit op.mat without a target asks
## which Arcane unit to summon, in the card select tray (always, even with one candidate, so the
## flow is the same every time). The answer turns this frame into that unit's Arcane summon.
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


## Stance step of a summon command. Commands summon only in the player's own Setup or Recovery
## Phase, where B3 enters the unit in Attack stance without asking (SummonOps.stance_choice_open).
## F8 (owner, 7 Dec 2026): the command's own stance ("Summon Attack" / "Summon Defense") is `fixed`.
## Owner, 10 Dec 2026: `ask` (an Extra Deck summon made in the prompt window, i.e. an Arcane Tribute whose command
## carries no stance) asks Attack or Defense instead of the B3 default.
func _stance_op(cmd: Dictionary, ask_stance: bool = false) -> Dictionary:
	var op := {"op": "pick_stance", "as": "stance", "cancellable": true, "slot": "$slot"}
	if String(cmd.get("stance", "")) in ["atk", "def"]:
		op["fixed"] = String(cmd["stance"])
	elif ask_stance:
		op["ask"] = true
	return op


## F8: "" when a summon command `cmd` of unit `uid` may use its stance; a unit that cannot be in Defense stance
## (no_defense) is refused "def". Asked only once the card is known to be the player's own.
func _summon_stance_check(uid: int, cmd: Dictionary) -> String:
	if String(cmd.get("stance", "")) == "def" and has_flag_raw(uid, "no_defense"):
		return SUMMON_NO_DEFENSE
	return ""


## B3 (owner feedback 2026-10-20): whether unit `uid` may change stance manually now. Always in
## the Setup Phase (rule 01: "Choose stance freely in Main Phase 1"); in the Recovery Phase only
## a unit summoned in this Recovery Phase, which entered in Attack stance without a choice, so its
## controller can still pick its initial stance ("the player can change if they wish").
func can_change_stance(uid: int) -> bool:
	if phase == PHASE_MAIN1:
		return true
	var inst: Dictionary = cards[uid]
	return phase == PHASE_MAIN2 and inst["summoned_turn"] == turn and String(inst.get("summoned_phase", "")) == PHASE_MAIN2


## Splits an effect's ops into its leading target/mode choices (made cancellable, so they
## can be chosen before any cost is paid) and the rest. User decision 2026-10-15.
## A lead mode only records the choice; its option ops apply (via `mode_apply`) where the
## rest begins, i.e. after the cost, the response window and the negation check.
func _lead_choices(ops: Array) -> Array:
	var lead := []
	var applies := []
	var i := 0
	# A Type declaration leads too (owner feedback 2026-10-18: Chaos Witch / Waang can cancel it), and
	# so does a zone pick (L9, 2026-11-05: Hypnotise's zone, chosen like a summon's before paying).
	while i < ops.size() and ops[i]["op"] in ["choose", "mode", "near_self", "declare_type", "pick_slot"] and not ops[i].get("random", false):
		if reveals_opp_pile(ops[i]):
			break                         # owner, 10 Dec 2026: no free look at the opponent's hidden pile
		var c: Dictionary = ops[i].duplicate()
		if c["op"] != "near_self":       # near_self only lists the units a following choice may pick
			c["cancellable"] = true
		if c["op"] == "mode":
			c["defer"] = "_mode%d" % i
			applies.append({"op": "mode_apply", "key": c["defer"], "options": c["options"]})
		lead.append(c)
		i += 1
	return [lead, applies + ops.slice(i)]


## Owner, 10 Dec 2026 ("Any effect that lets you pick a card from the opponent's spent ... should not let you cancel
## once you've seen into the opponent's spent, they can't be used as free spent vision"): true for a choice that
## shows its own chooser cards of the opponent's hidden pile (Spent, Hand, Draw, Exhaust, Extra Deck): Into the Void
## (101), Kingpin of the Marked Claw (218). Such a choice never leads an activation (_lead_choices): it is asked after
## the cost is paid (Kingpin's 10 HP Damage, a Spell's AP) and the response window, and it cannot be cancelled. A
## pick the opponent makes from their own pile (`chooser` "opp", Yamata) reveals nothing and is not one.
static func reveals_opp_pile(op: Dictionary) -> bool:
	if String(op.get("op", "")) != "choose" or op.get("random", false) or String(op.get("chooser", "self")) != "self":
		return false
	var sel: Dictionary = op.get("sel", {})
	return String(sel.get("side", "any")) in ["opp", "any"] and String(sel.get("kind", "unit")) in HIDDEN_PILES + ["spent_or_draw"]


## A set Spell turns face up when its activation is committed (after any target choice).
func _op_flip_set_spell(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	cards[f["src"]]["face_up"] = true
	add_log("%s activates set Spell %s." % [pname(f["ctl"]), name_of(f["src"])])
	add_fx({"k": "spotlight", "p": f["ctl"], "id": d(f["src"])["id"], "how": "activate", "at": fx_pos(f["src"])})
	emit("spell_activated", {"player": f["ctl"], "card": f["src"]})
	return R.CONT


func _spell_ops(uid: int, body = null) -> Array:
	var p: int = cards[uid]["owner"]
	var ops := [{"op": "to_limbo"},
		{"op": "window", "event": {"name": "activate", "player": p, "card": uid, "text": "%s casts %s" % [pname(p), name_of(uid)]}},
		{"op": "check_negated"}]
	ops += script_of(uid)["spell"] if body == null else body
	# Replay (owner's CSV, 11 Dec 2026): an unused Replay resolves the Spell's effect once more (SpecialOps._op_replay).
	ops += replay_op(uid, script_of(uid)["spell"])
	# Rewards v2: a resolved Spell is "played": its play-time upgrades fire after its own effect.
	ops.append({"op": "upgrades", "target": uid, "p": p})
	ops.append({"op": "finish_card", "target": "self"})
	return ops


# ---------------------------------------------------------------- command ops

func _op_pay(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	var cost := current_cost(uid)
	if cost > players[f["ctl"]]["ap"]:
		add_log("Not enough AP; action fails.")
		return R.END
	players[f["ctl"]]["ap"] -= cost
	note("play", {"uid": uid, "p": f["ctl"], "ap": cost, "set": f["ops"].any(func(o): return o["op"] == "set_card")})
	add_log("%s pays %d AP (AP %d)." % [pname(f["ctl"]), cost, players[f["ctl"]]["ap"]])
	# Owner, 10 Dec 2026 (b) #42: a Power's cost reduction (Reinforcements, Magical Council, Saboteurs' Guild, The Old
	# Way) is a regular Ongoing effect, not an activated Power Effect: paying a lowered cost opens no window (Hot Stove
	# does not answer it). It used to (2026-11-16, `discount_powers`).
	return R.CONT


## A cast Spell leaves the Hand while resolving.
func _op_to_limbo(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	if cards[uid]["zone"] == "hand":
		_remove_from_zone(uid)
		cards[uid]["zone"] = "limbo"
		add_log("%s casts %s." % [pname(f["ctl"]), name_of(uid)])
		add_fx({"k": "spotlight", "p": f["ctl"], "id": d(uid)["id"], "how": "cast"})   # the Spell is public now
		emit("spell_activated", {"player": f["ctl"], "card": uid})
	return R.CONT


## 2026-12-03 (owner): a negation cancels the effect only. A card that would have gone to Spent had its effect
## not been negated (a cast Spell, a set Spell activated) still goes there, as a used card (or to Exhaust if it
## says so); a card that would have stayed (a Unit or a Power: an ability, a Power being played) stays on the
## Field. AP already paid is not refunded. (It used to destroy the card.)
func _op_check_negated(f: Dictionary, op: Dictionary) -> int:
	note("activation", {"frame": f})
	if f["negated"]:
		add_log("%s was negated." % f["label"])
		var uid: int = f["src"]
		fizzle_fx(uid, "negated", int(f["ctl"]))   # owner, 14 Dec 2026 (#23): on the card, before a used one leaves
		if cards.has(uid) and (cards[uid]["zone"] == "limbo" or (cards[uid]["zone"] == "backrow" and category(uid) in ["spell", "trap"])):
			_finish_used_card(uid, f)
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


## Negates the activation that opened the current response window and destroys that card.
func _op_negate(f: Dictionary, op: Dictionary) -> int:
	for i in range(stack.size() - 1, -1, -1):
		var other: Dictionary = stack[i]
		if other != f and other["src"] == f["event"].get("card", -2) and other["label"] != "response window":
			other["negated"] = true
			break
	return R.CONT


## J11 (owner feedback 2026-10-22): which unit the plate's Sacrifice Unit button sacrifices: a
## cancellable pick among the units that may be sacrificed now. The pick becomes the frame's card.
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


## J11: the last word before a sacrifice from the plate button (a sacrifice cannot be undone):
## "Sacrifice" goes on; Cancel (or Esc) ends it and nothing happens.
func _op_sacrifice_confirm(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		if int(ans[0]) == 1:
			return R.CONT
		add_log("", {f["ctl"]: "Cancelled %s." % f["label"]})
		return R.END
	return ask(f, f["ctl"], "confirm", "Sacrifice %s for +1 AP?" % name_of(f["src"]),
		[{"v": 1, "label": SACRIFICE_YES}], 1, 1, true)


func _op_sacrifice(f: Dictionary, op: Dictionary) -> int:
	var uid: int = f["src"]
	var p: int = f["ctl"]
	if not unit_on_field(uid) or cannot_be_tributed(uid):
		return R.END                      # 2026-11-18: a unit that cannot be Sacrificed never is
	var label := name_of(uid)
	# D6: presentation of the sacrifice (a public unit consumed into AP), taken before it leaves the field.
	var sfx := {"k": "sacrifice", "p": p, "at": fx_pos(uid), "id": d(uid)["id"], "stance": String(cards[uid].get("stance", "atk")),
		"dest": "exhaust" if has_flag_raw(uid, "exhaust_on_spent") else "spent"}
	var snap := _leave_field(uid, "spent", "sacrifice")
	add_log("%s sacrifices %s." % [pname(p), label])
	add_fx(sfx)
	change_ap(p, 1, " (sacrifice)")
	emit("sacrificed", {"self": uid, "ctl": p, "player": p, "snapshot": snap, "debilitated": snap["st"].get("debilitate", 0) > 0})
	emit("tribute_or_sacrifice", {"self": uid, "ctl": p, "player": p, "debilitated": snap["st"].get("debilitate", 0) > 0})
	# 2026-11-24 Phoenix Golem (217): the sacrificed unit's last zone, Type and Race as it left the Field.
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
