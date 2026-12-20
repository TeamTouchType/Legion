class_name EffectEngine
extends GameCore
## Resumable effect resolution: a stack of frames, each a list of typed operations
## with a program counter. Operations that need a player decision create a pending
## choice and suspend; the answer resumes the same frame. Nothing here interprets
## English card text — card behaviour is declared in CardScripts as op lists.

enum R { CONT, WAIT, STAY, END }

## The three answers of a Trap response window. "Skip" declines this window only; "Skip for the rest of this turn"
## declines every window until the turn ends.
const TRAP_SKIP := "Skip"
const TRAP_SKIP_NONE := "Skip (no Trap can respond)"
const TRAP_PASS_TURN := "Skip for the rest of this turn"
## Option values of the two declining answers (an Activate option's value is the Trap's uid).
const TRAP_V_SKIP := -1
const TRAP_V_PASS_TURN := -2
## A seat's Trap response prompts (players[p]["trap_prompts"]), picked with the Trap Prompts button. "eligible"
## (Usable, the default): asked only when one of their Traps can respond (the pause shows an eligible Trap exists).
## "always": asked whenever they hold a face-down card set before this turn that some Trap could answer from, whether
## or not one of theirs can, so the pause reveals nothing. "off": never asked, so their Traps never respond.
const TRAP_PROMPT_ELIGIBLE := "eligible"
const TRAP_PROMPT_ALWAYS := "always"
const TRAP_PROMPT_OFF := "off"
const TRAP_PROMPT_MODES := [TRAP_PROMPT_ELIGIBLE, TRAP_PROMPT_ALWAYS, TRAP_PROMPT_OFF]

## Frames; back() is resolving.
var stack: Array = []
## {uid, ctl, ops, label, event}.
var trigger_queue: Array = []
## Response-window events awaiting a frame.
var window_queue: Array = []
## Current choice, empty when none.
var pending: Dictionary = {}
var _next_choice_id: int = 1
## The id of the latest "st_would_destroy" window (EffectOps._dome_window, Mithral Dome).
var dome_seq: int = 0


## A finished game (lethal damage, concession, host claim) drops any open prompt and
## pending resolution so no stale choice survives into views.
func _on_game_over() -> void:
	pending = {}
	stack.clear()
	trigger_queue.clear()
	window_queue.clear()


# ---------------------------------------------------------------- frames

## Builds an effect frame for card src controlled by ctl.
func make_frame(src: int, ctl: int, ops: Array, label: String, event: Dictionary = {}) -> Dictionary:
	return {"src": src, "ctl": ctl, "ops": ops, "pc": 0, "vars": {}, "label": label,
		"event": event, "negated": false, "committed": false}


## The status batch of frame `f` (GameCore.apply_status). Every status one effect resolution applies counts as applied
## at the same time, so 1 Cleanse (or Curse) stack prevents all of that effect's Debuffs (or Buffs) on a unit, then
## decrements once.
func status_batch(f: Dictionary) -> Dictionary:
	if not f["vars"].has("_status_batch"):
		f["vars"]["_status_batch"] = {}
	return f["vars"]["_status_batch"]


## Pushes a frame to resolve.
func push_frame(f: Dictionary) -> void:
	stack.append(f)


## Runs resolution until a choice is needed, the stack empties or the game ends.
func run() -> void:
	var guard := 0
	while winner == -1 and pending.is_empty():
		enforce_stance_locks()
		guard += 1
		if guard > 20000:
			push_error("effect loop guard tripped")
			add_log("[engine] resolution aborted: loop guard")
			stack.clear()
			break
		if not window_queue.is_empty() or not trigger_queue.is_empty():
			# Windows go underneath, triggers on top: a destroyed card's own effects
			# (and other triggered effects) resolve before listening Traps respond.
			var wins: Array = window_queue.duplicate()
			window_queue.clear()
			for i in range(wins.size() - 1, -1, -1):
				push_frame(make_frame(-1, opp(active), [{"op": "window", "event": wins[i]}], "response window", wins[i]))
			if not trigger_queue.is_empty():
				_flush_triggers()
			continue
		if stack.is_empty():
			break
		var f: Dictionary = stack.back()
		if f["pc"] >= f["ops"].size():
			stack.pop_back()
			continue
		var op: Dictionary = f["ops"][f["pc"]]
		var r: int = _exec(f, op)
		match r:
			R.CONT:
				f["pc"] += 1
			R.END:
				stack.erase(f)
			R.WAIT, R.STAY:
				pass
	if winner != -1:
		stack.clear()
		pending = {}
		trigger_queue.clear()
		window_queue.clear()


## Dragon Rider: "If this Unit is Protected by a Dragon Unit: this Unit cannot be in Attack Stance". True while unit
## `uid` is such a unit (its effect not suppressed).
func attack_stance_locked(uid: int) -> bool:
	if not has_flag(uid, "rider_no_attack"):
		return false
	var pr := protector_of(uid)
	return pr != -1 and unit_race(pr) == "Dragon"


## Puts every unit that cannot be in Attack stance right now (attack_stance_locked) in Defense stance. Checked before
## each resolution step, so a Dragon arriving in front of a Dragon Rider, or the Rider moving behind one, takes effect
## at once. A Paralysed Rider keeps its Attack stance (Paralyse stops every Stance change) until its Paralyse is gone;
## it cannot declare an Attack meanwhile (BattleOps).
func enforce_stance_locks() -> void:
	for p in [0, 1]:
		for u in field_units(p):
			if cards[u]["stance"] == "atk" and attack_stance_locked(u) and status_count(u, "paralyse") <= 0:
				cards[u]["stance"] = "def"
				add_log("%s is protected by %s, so it cannot be in Attack stance: it changes to Defense stance." % [name_of(u), name_of(protector_of(u))])
				add_fx({"k": "stance", "at": fx_pos(u), "to": "def"})


func _exec(f: Dictionary, op: Dictionary) -> int:
	var fn := "_op_" + String(op["op"])
	if not has_method(fn):
		push_error("unknown op " + fn)
		add_log("[engine] unsupported operation %s" % op["op"])
		return R.CONT
	var outer := log_frame
	log_frame = f   # add_log masks the label of a hidden card's effect
	var r: int = call(fn, f, op)
	log_frame = outer
	return r


# ---------------------------------------------------------------- choices

## Creates a pending choice. options: [{v, label, uid?}]. Returns R.WAIT.
func ask(f: Dictionary, player: int, kind: String, prompt: String, options: Array,
		min_n: int = 1, max_n: int = 1, cancellable: bool = false, extra: Dictionary = {}) -> int:
	pending = {"id": _next_choice_id, "player": player, "kind": kind, "prompt": prompt,
		"options": options, "min": min_n, "max": max_n, "cancellable": cancellable,
		"source": f["src"], "label": f["label"]}
	pending.merge(extra)
	# A triggered effect's own decision to be used (a Yes/No "confirm", or an optional pick Skip declines) is a
	# reaction to the event that set it off: the prompt carries that event and the reacting card so the panel shows
	# them (MatchView._pending_view; the same prompt layout as a Trap's).
	if f.get("reaction", false) and not pending.has("reaction") and is_use_choice(kind, options):
		pending["reaction"] = true
		pending["event"] = slim_event(f["event"])
		pending["reactor"] = int(f["src"])
		pending["react_when"] = String(f.get("react_when", ""))
		pending["react_upgrade"] = String(f.get("react_upgrade", ""))
	_next_choice_id += 1
	f["_waiting"] = true
	return R.WAIT


## True for the prompt of an effect's decision to be used: a "confirm" (Yes / No), or a "select" of one card with a
## Skip (an optional pick, EffectOps._op_choose).
static func is_use_choice(kind: String, options: Array) -> bool:
	if kind == "confirm":
		return true
	return kind == "select" and options.any(func(o): return int(o.get("v", 0)) == -1)


## Keys of an event a prompt shows (the cards it is about, who acted). Values are uids, seats and names only.
const EVENT_KEYS := ["name", "self", "unit", "victim", "card", "attacker", "target", "player", "ctl", "by"]


## The part of event `ev` a reaction prompt carries (EVENT_KEYS; never a snapshot or last-known state).
static func slim_event(ev: Dictionary) -> Dictionary:
	var out := {}
	for k in EVENT_KEYS:
		if ev.has(k) and (ev[k] is int or ev[k] is String or ev[k] is float):
			out[k] = ev[k]
	return out


## Returns the answer stored for the current op, or null if none yet.
func take_answer(f: Dictionary) -> Variant:
	if f.has("_ans"):
		var a = f["_ans"]
		f.erase("_ans")
		f.erase("_waiting")
		return a
	return null


## Validates and applies a choice answer. Returns an error string or "".
func answer_choice(player: int, choice_id: int, values: Array) -> String:
	if pending.is_empty() or pending["id"] != choice_id:
		return "No such pending choice."
	if pending["player"] != player:
		return "This choice belongs to the other player."
	var allowed := {}
	for o in pending["options"]:
		allowed[o["v"]] = true
	var seen_ids := {}
	for v in values:
		if not allowed.has(v):
			return "Invalid option."
		if seen_ids.has(v):
			return "Duplicate option."
		seen_ids[v] = true
	if values.size() < pending["min"] or values.size() > pending["max"]:
		return "Choose between %d and %d options." % [pending["min"], pending["max"]]
	if pending.has("min_total"):
		var total := 0
		for v in values:
			total += maxi(current_cost(v), 0)
		# Spirit materials must match the requirement exactly (no overpayment).
		if pending.get("total_exact", false):
			if total != int(pending["total_required"]):
				return "Selected materials total %d; exactly %d required." % [total, int(pending["total_required"])]
		elif total < pending["min_total"]:
			return "Selected materials total %d; %d required." % [total, pending["min_total"]]
	var f: Dictionary = stack.back()
	f["_ans"] = values
	pending = {}
	run()
	return ""


## Cancels a cancellable pending choice: the frame is discarded before any commit.
func cancel_choice(player: int, choice_id: int) -> String:
	if pending.is_empty() or pending["id"] != choice_id:
		return "No such pending choice."
	if pending["player"] != player:
		return "This choice belongs to the other player."
	if not pending["cancellable"]:
		return "This choice cannot be cancelled."
	var f: Dictionary = stack.back()
	if f["committed"]:
		return "Action already committed."
	stack.pop_back()
	pending = {}
	add_log("", {player: "Cancelled %s." % f["label"]})
	run()
	return ""


## Option dictionary selecting a card by uid.
func card_option(uid: int, label: String = "") -> Dictionary:
	return {"v": uid, "uid": uid, "label": label if label != "" else name_of(uid)}


# ---------------------------------------------------------------- references and selectors

## Resolves a player reference of a frame to a seat.
func who(f: Dictionary, w: Variant) -> int:
	if w is int:
		return w
	match w:
		"self":
			return f["ctl"]
		"opp":
			return opp(f["ctl"])
		"active":
			return active
	return f["ctl"]


## Resolves a target reference to an Array of uids still present.
func refs(f: Dictionary, ref: Variant) -> Array:
	var out := []
	if ref is Array:
		out = ref.duplicate()
	elif ref is int:
		out = [ref]
	elif ref is String:
		if ref == "self":
			out = [f["src"]]
		elif ref.begins_with("$"):
			var v = f["vars"].get(ref.substr(1), [])
			out = v.duplicate() if v is Array else [v]
		elif ref.begins_with("event."):
			var v = f["event"].get(ref.substr(6), -1)
			out = v.duplicate() if v is Array else [v]
	return _trap_immune_filter(f, out.filter(func(u): return u is int and cards.has(u)))


## The Lone Warrior (38): "This Unit is Unaffected by Trap Effects": an effect whose source is a Trap neither selects
## nor reaches a unit with the `trap_immune` flag.
func _trap_immune_filter(f: Dictionary, uids: Array) -> Array:
	var src: int = int(f.get("src", -1))
	if not cards.has(src) or category(src) != "trap":
		return uids
	return uids.filter(func(u): return not (unit_on_field(u) and has_flag(u, "trap_immune")))


## Returns uids matching a selector, relative to frame f.
func select(f: Dictionary, sel: Dictionary) -> Array:
	var kind: String = sel.get("kind", "unit")
	var side: String = sel.get("side", "any")
	var sides: Array = []
	match side:
		"self": sides = [f["ctl"]]
		"opp": sides = [opp(f["ctl"])]
		_: sides = [f["ctl"], opp(f["ctl"])]
	var pool := []
	for p in sides:
		match kind:
			"unit": pool += field_units(p)
			"facedown": pool += backrow_cards(p).filter(func(u): return not is_face_up(u))
			"backrow": pool += backrow_cards(p)
			"power": pool += power_cards(p)
			"field_card": pool += field_cards(p)
			"hand", "draw", "spent", "exhaust", "extra": pool += players[p][kind]
			"spent_or_draw": pool += players[p]["spent"] + players[p]["draw"]
	var out := pool.filter(func(u): return _matches(f, u, sel))
	# Extremes are taken among otherwise-matching candidates; ties stay choosable.
	if sel.get("max_atk", false) and not out.is_empty():
		var best := -1
		for u in out:
			best = maxi(best, atk_of(u))
		out = out.filter(func(u): return atk_of(u) == best)
	if sel.get("min_atk", false) and not out.is_empty():
		var low := 1 << 30
		for u in out:
			low = mini(low, atk_of(u))
		out = out.filter(func(u): return atk_of(u) == low)
	return _trap_immune_filter(f, out)


func _matches(f: Dictionary, uid: int, sel: Dictionary) -> bool:
	var src: int = f["src"]
	for key in sel:
		var want = sel[key]
		match key:
			"kind", "side", "max_atk", "min_atk":
				pass
			"has_type":
				if not is_unit(uid) or (unit_type(uid) != "") != want: return false
			"atk_below_self":
				if not unit_on_field(src) or not is_unit(uid) or atk_of(uid) >= atk_of(src): return false
			"not_self":
				if uid == src: return false
			"race":
				if not is_unit(uid) or unit_race(uid) != want: return false
			"type_not":
				# A unit that is not (yet) of this Type.
				if not is_unit(uid) or unit_type(uid) == want: return false
			"type":
				var t = want
				if want == "$self_type":
					t = unit_type(src)
				elif want == "$snap_type":
					t = f["event"].get("type", "")
					if t == "": return false
				if not is_unit(uid) or unit_type(uid) != t: return false
			"category":
				if not (category(uid) in want): return false
			"unit_card":
				if is_unit(uid) != want: return false
			"basic":
				if (category(uid) == "basic_unit") != want: return false
			"cost_max":
				var cc := current_cost(uid)
				if cc < 0 or cc > want: return false
			"cost_eq":
				var target_cost = eval_num(f, want)
				if current_cost(uid) != target_cost: return false
			"race_eq":
				var r := refs(f, want)
				if r.is_empty() or unit_race(uid) != unit_race(r[0]): return false
			"type_eq":
				# Same Type as a reference unit; a typeless reference matches nothing.
				var rt := refs(f, want)
				if rt.is_empty() or unit_type(rt[0]) == "" or not is_unit(uid) or unit_type(uid) != unit_type(rt[0]): return false
			"atk_min":
				if not is_unit(uid) or _pile_atk(uid) < want: return false
			"atk_max":
				if not is_unit(uid) or _pile_atk(uid) > want: return false
			"def_max":
				if not is_unit(uid) or _pile_def(uid) > want: return false
			"def_min":
				if not is_unit(uid) or _pile_def(uid) < want: return false
			"has_buff":
				if has_any_buff(uid) != want: return false
			"has_debuff":
				if has_any_debuff(uid) != want: return false
			"has_status":
				if status_count(uid, want) <= 0: return false
			"revealed":
				if is_revealed(uid) != want: return false   # a state of the card, not a status
			"column":
				var col := _col_any(src)
				if col == -1 or not on_field(uid) or _col_any(uid) != col: return false
			"adjacent":
				if not unit_on_field(src) or not unit_on_field(uid): return false
				if not (uid in adjacent_units(src)): return false
			"unprotected":
				if cards[uid]["zone"] != "unit" or is_protected(uid) == want: return false
			"stance":
				if cards[uid]["zone"] != "unit" or cards[uid]["stance"] != want: return false
			"spell_trap":
				if not (category(uid) in ["spell", "trap"]): return false
			"card_id":
				# A specific card (Divine Serpent - Soul names the Head, Body and Tail).
				if int(cards[uid]["id"]) != int(want): return false
			"not_card_id":
				# None of these card ids (Obsessive Gratification: a Shameful Regret is never sent to Spent).
				if int(cards[uid]["id"]) in want: return false
			"playable":
				# A Power put into play by an effect still obeys its own activation limit (GameCore.power_play_blocked).
				if want and category(uid) == "power" and power_play_blocked(uid, f["ctl"]) != "": return false
			"in":
				if not (uid in refs(f, want)): return false
			"destroyable":
				# A choice feeding a destroy (CardScripts marks it) offers only cards it can destroy, as far as its
				# chooser can see.
				if want and on_field(uid) and not destroyable_for(uid, int(f["ctl"])): return false
			"type_or_race_of_event":
				# Phoenix Golem (217): a Unit with the event unit's Type OR Race, as it was when it left the Field
				# (the event's "type" / "race").
				var et := String(f["event"].get("type", ""))
				var er := String(f["event"].get("race", ""))
				if not is_unit(uid): return false
				if not ((et != "" and unit_type(uid) == et) or (er != "" and unit_race(uid) == er)): return false
			_:
				push_error("unknown selector key \"%s\"" % key)
				return false
	return true


func _col_any(uid: int) -> int:
	var inst: Dictionary = cards[uid]
	if inst["zone"] == "unit":
		return slot_col(inst["slot"])
	if inst["zone"] == "backrow":
		return inst["slot"]
	# A card that just left the Field keeps its last column for its own triggers.
	if inst["orig_slot"] >= 0:
		return slot_col(inst["orig_slot"])
	return -1


## Stats for units in piles use printed values; field units use live values.
func _pile_atk(uid: int) -> int:
	return atk_of(uid) if unit_on_field(uid) else base_atk(uid)


func _pile_def(uid: int) -> int:
	return def_of(uid) if unit_on_field(uid) else base_def(uid)


# ---------------------------------------------------------------- expressions and conditions

## Evaluates a number expression in frame f.
func eval_num(f: Dictionary, x: Variant) -> int:
	if x is int:
		return x
	if x is float:
		return int(x)
	if x is String and x.begins_with("$"):
		var v = f["vars"].get(x.substr(1), 0)
		return v if v is int else (v.size() if v is Array else 0)
	if x is Dictionary:
		var base := 0
		if x.has("count"):
			base = select(f, x["count"]).size()
		elif x.has("stat"):
			var r := refs(f, x.get("of", "self"))
			if r.is_empty():
				base = 0
			elif not unit_on_field(r[0]) and f["event"].get("lks", {}).has(r[0]):
				base = f["event"]["lks"][r[0]][x["stat"]]   # last-known state
			else:
				base = _pile_atk(r[0]) if x["stat"] == "atk" else _pile_def(r[0])
		elif x.has("status"):
			var r2 := refs(f, x.get("of", "self"))
			base = 0 if r2.is_empty() else status_count(r2[0], x["status"])
		elif x.has("pile"):
			if String(x.get("who", "")) == "both":
				# "yours and your opponent's Exhaust" together.
				base = players[0][x["pile"]].size() + players[1][x["pile"]].size()
			else:
				base = players[who(f, x.get("who", "self"))][x["pile"]].size()
		elif x.has("sum_atk"):
			for u in select(f, x["sum_atk"]):
				base += atk_of(u)
		elif x.has("sum_def"):
			for u in select(f, x["sum_def"]):
				base += def_of(u)
		elif x.has("value"):
			base = eval_num(f, x["value"])
		elif x.has("runes_used"):
			# Roma (96): "for each Rune used for its Summon" (SummonOps._op_tribute records it; cleared when the unit
			# leaves the Field).
			var ru := refs(f, x["runes_used"])
			base = 0 if ru.is_empty() else int(cards[ru[0]].get("runes_used", 0))
		elif x.has("event_num"):
			# A number carried by the frame's event (Reaper Crab 233: the event's "battle_damage").
			base = int(f["event"].get(String(x["event_num"]), 0))
		elif x.has("cost_of"):
			var r3 := refs(f, x["cost_of"])
			base = -99 if r3.is_empty() else current_cost(r3[0])
		elif x.has("unique_races"):
			var races := {}
			for u in field_units(who(f, x["unique_races"])):
				if unit_race(u) != "":
					races[unit_race(u)] = true
			base = races.size()
		elif x.has("min_atk"):
			var units := select(f, x["min_atk"])
			if units.is_empty():
				base = 0
			else:
				base = 1 << 30
				for u in units:
					base = mini(base, atk_of(u))
		return base * int(x.get("mul", 1)) + int(x.get("add", 0))
	return 0


## Evaluates a condition in frame f.
func eval_cond(f: Dictionary, cond: Dictionary) -> bool:
	for key in cond:
		var v = cond[key]
		match key:
			"other_in_column":
				if not unit_on_field(f["src"]): return false
				var col := column_of(f["src"])
				var found := false
				for u in field_units(f["ctl"]):
					if u != f["src"] and column_of(u) == col:
						found = true
				if found != v: return false
			"count":
				var n := select(f, v).size()
				if cond.has("min") and n < cond["min"]: return false
				if cond.has("max") and n > cond["max"]: return false
			"min", "max":
				pass
			"num":
				# A number expression (eval_num) within the cond's min / max.
				var nv := eval_num(f, v)
				if cond.has("min") and nv < int(cond["min"]): return false
				if cond.has("max") and nv > int(cond["max"]): return false
			"opp_units_more_by":
				# "If your opponent controls 3 or more Units than you" (Soul of Benevolent Protection).
				if field_units(opp(f["ctl"])).size() < field_units(f["ctl"]).size() + int(v): return false
			"hp_lower":
				if (players[f["ctl"]]["hp"] < players[opp(f["ctl"])]["hp"]) != v: return false
			"opp_hp_more_by":
				# "If your opponent has at least 30 HP more than you" (Soul of Malevolent Destruction).
				if int(players[opp(f["ctl"])]["hp"]) < int(players[f["ctl"]]["hp"]) + int(v): return false
			"self_has_debuff":
				if not cards.has(f["src"]) or has_any_debuff(f["src"]) != v: return false
			"var_off_field":
				# The card chosen into var `v` is no longer on the Field (it was destroyed; a Shield or other
				# prevention keeps it there). Akiramari (146).
				var vf := refs(f, "$" + String(v))
				if vf.is_empty() or vf.any(func(u): return on_field(u)): return false
			"var_owned":
				# The card chosen into var `v` belongs to the frame's controller (checked after it moved).
				var vo := refs(f, "$" + String(v))
				if vo.is_empty() or cards[vo[0]]["owner"] != f["ctl"]: return false
			"free_power_zone":
				if free_power_slots(f["ctl"]).is_empty() == v: return false
			"event_card_destroyable":
				# The activated card is still on the Field and can be destroyed (destroy_block), or is a Spell
				# resolving in limbo.
				var ec2: int = f["event"].get("card", -1)
				if (cards.has(ec2) and ((on_field(ec2) and destroy_block(ec2) == "") or cards[ec2]["zone"] == "limbo")) != v: return false
			"self_front":
				if not unit_on_field(f["src"]) or (slot_row(cards[f["src"]]["slot"]) == 0) != v: return false
			"my_turn":
				if (active == f["ctl"]) != v: return false
			"event_category":
				# The event's unit is of this card category ("fusion": Alasdair the Inventor).
				var eu: int = int(f["event"].get("unit", -1))
				if not cards.has(eu) or String(d(eu)["category"]) != String(v): return false
			"self_def":
				# The frame's unit is on the Field in Defence Stance (Shen).
				if (unit_on_field(f["src"]) and cards[f["src"]]["stance"] == "def") != v: return false
			"protecting":
				if (protected_by(f["src"]) != -1) != v: return false
			"protected":
				if (unit_on_field(f["src"]) and is_protected(f["src"])) != v: return false
			"event_atk_min":
				var ea: int = f["event"].get("card", -1)
				if not cards.has(ea) or not unit_on_field(ea) or atk_of(ea) < v: return false
			"and":
				for sub_cond in v:
					if not eval_cond(f, sub_cond): return false
			"self_status_min":
				# At least v.n of status v.s on the frame's card (Soul of Burning Revenge).
				if not cards.has(f["src"]) or status_count(f["src"], String(v["s"])) < int(v["n"]): return false
			"domain":
				# The frame's card is a Domain Tesseract whose sub-effect v ("FIRE", "GOD"...) is active.
				if not domain_active(int(f["src"]), String(v)): return false
			"event_ability":
				# The event is a card's ability being activated (MatchEngine._push_ability), not a card being played.
				if bool(f["event"].get("ability", false)) != bool(v): return false
			"event_card_category":
				# The event's card is of this category ("power": a Power's ability activated, Domain Tesseract - Type LIGHTNING).
				var ecc: int = int(f["event"].get("card", -1))
				if not cards.has(ecc) or category(ecc) != String(v): return false
			"event_by_opp":
				# The event's player (who activated the Spell / Trap / Power) is the frame controller's opponent.
				if (int(f["event"].get("player", -1)) == opp(int(f["ctl"]))) != bool(v): return false
			"self_mark":
				# A mark set on the card (GameCore.mark: "has destroyed a unit", "has had Eternal applied").
				if not cards.has(f["src"]) or not cards[f["src"]].get("marks", {}).has(String(v)): return false
			"opp_units_at_least_mine":
				# "If your opponent Controls the same or more Units" (Grandmother Kaya).
				if (field_units(opp(f["ctl"])).size() >= field_units(f["ctl"]).size()) != v: return false
			"self_lantern":
				# "If your 'Tyrant's Lantern' affects this Unit" (Edwin 16, Solomon 37): a Lantern played this turn by
				# the unit's controller (the player using the Transform) hit it.
				var lt: Dictionary = cards[f["src"]].get("lantern_t", {}) if cards.has(f["src"]) else {}
				var hit: bool = unit_on_field(f["src"]) and int(lt.get("turn", -1)) == turn and int(lt.get("by", -1)) == int(cards[f["src"]]["ctl"])
				if hit != v: return false
			"event_from":
				# The summoned unit came from this pile ("extra": Faustian Pact).
				if String(f["event"].get("from", "")) != String(v): return false
			"event_adjacent":
				# The event unit's last zone (`orig_slot`, it has left the Field) was adjacent to the frame's unit on
				# the controller's side (Phoenix Golem).
				var os: int = int(f["event"].get("orig_slot", -1))
				var near: bool = unit_on_field(f["src"]) and os >= 0 and int(f["event"].get("ctl", -1)) == int(cards[f["src"]]["ctl"]) \
					and os in adjacent_slots(cards[f["src"]]["slot"])
				if near != v: return false
			_:
				push_error("unknown condition key \"%s\"" % key)
				return false
	return true


# ---------------------------------------------------------------- auras

## Continuous stat modifiers currently applying to unit `uid` ("aura" in the card scripts). Recomputed on every read.
## "id" and "fx" name the source card and which of its auras it is, for the details pane.
func auras_for(uid: int) -> Array:
	var out := []
	for p in [0, 1]:
		for src in field_units(p) + power_cards(p):
			if is_debilitated(src):
				continue
			var auras: Array = script_of(src).get("aura", [])
			for ai in auras.size():
				var a: Dictionary = auras[ai]
				if _aura_applies(src, uid, a):
					var f := make_frame(src, p, [], "")
					out.append({"atk": eval_num(f, a.get("atk", 0)), "def": eval_num(f, a.get("def", 0)), "src": name_of(src),
						"id": int(d(src)["id"]), "fx": "aura %d" % ai})
	return out


func _aura_applies(src: int, uid: int, a: Dictionary) -> bool:
	var sp: int = cards[src]["ctl"]
	var f := make_frame(src, sp, [], "")
	if a.has("cond") and not eval_cond(f, a["cond"]):
		return false
	match a["to"]:
		"self":
			if uid != src: return false
		"adjacent":
			if cards[src]["zone"] != "unit" or not (uid in adjacent_units(src)): return false
		"protector":
			if protector_of(src) != uid: return false
		"protector_dragon":
			if protector_of(src) != uid or unit_race(uid) != "Dragon": return false
		"own_units":
			if cards[uid]["ctl"] != sp: return false
		"opp_units":
			if cards[uid]["ctl"] == sp: return false
	if a.has("filter") and not _matches(f, uid, a["filter"]):
		return false
	return true


# ---------------------------------------------------------------- triggers

## Queues abilities of every card listening for `event_name`. Each listener's
## script entry has "on": [{"when": name, "cond": {...}, "ops": [...]}].
func emit(event_name: String, ev: Dictionary) -> void:
	ev["name"] = event_name
	var candidates := []
	for p in [active, opp(active)]:
		candidates += field_units(p) + power_cards(p) + backrow_cards(p).filter(func(u): return is_face_up(u))
	# Destroyed/left cards still trigger their own "self" events via snapshot.
	var self_uid: int = ev.get("self", -1)
	if self_uid != -1 and not (self_uid in candidates):
		candidates.append(self_uid)
	for uid in candidates:
		var entry := script_of(uid)
		for t in entry.get("on", []):
			if t["when"] != event_name:
				continue
			if not _listener_ok(uid, t, ev):
				continue
			var ctl: int = cards[uid]["ctl"] if on_field(uid) else ev.get("ctl", cards[uid]["owner"])
			var item := {"uid": uid, "ctl": ctl, "ops": t["ops"], "label": "%s (%s)" % [name_of(uid), t.get("text", event_name)], "event": ev}
			# The order choice names what each trigger does ("Travelwarden (Add 1 Rune)"), not what set it off; the
			# log keeps `label`.
			var does := CardScriptText.effect_summary(t["ops"])
			item["choice"] = "%s (%s)" % [name_of(uid), does if does != "" else t.get("text", event_name)]
			# The card's own effect while it is hidden from the opponent (a Spirit material exhausted from Spent,
			# `hidden` on its event): its name stays private (GameCore.frame_source_hidden).
			if ev.get("hidden", false) and uid == self_uid:
				item["hidden"] = true
			trigger_queue.append(item)
	# Cursed Idol: "First time this Unit is Tributed, you can apply 6 Poison to a Unit." A Tribute (Fusion, Arcane,
	# Spirit; from the Field, Hand or Spent), not a Sacrifice. An upgrade, not the Unit's effect: it fires even when
	# the Unit is Debilitated or Unit Effects are locked.
	if event_name == "tribute_or_sacrifice" and ev.get("tribute", false) and upgrade_ready(self_uid, CardUpgrades.CURSED_IDOL):
		var n := CardUpgrades.amount(CardUpgrades.CURSED_IDOL)
		var lab := CardUpgrades.display_name(CardUpgrades.CURSED_IDOL)
		_queue_upgrade(self_uid, int(ev.get("ctl", cards[self_uid]["owner"])), CardUpgrades.CURSED_IDOL, [
			{"op": "upgrade_fire", "key": CardUpgrades.CURSED_IDOL, "target": self_uid},
			{"op": "choose", "sel": {"kind": "unit"}, "as": "u", "optional": true, "prompt": "%s: apply %d Poison to a unit?" % [lab, n]},
			{"op": "status", "target": "$u", "s": "poison", "n": n}], ev, ev.get("hidden", false))


## Queues upgrade `key` of card `uid` (controller `ctl`) as a triggered item resolving `ops` (it opens no response
## window: an upgrade is not a card's effect, so nothing negates it). `hidden`: the card left a hidden pile unseen.
func _queue_upgrade(uid: int, ctl: int, key: String, ops: Array, ev: Dictionary, hidden: bool = false) -> void:
	var lab := "%s (%s)" % [name_of(uid), CardUpgrades.display_name(key)]
	var item := {"uid": uid, "ctl": ctl, "ops": ops, "label": lab, "choice": lab, "event": ev, "upgrade": true, "upgrade_key": key}
	if hidden:
		item["hidden"] = true
	trigger_queue.append(item)


func _listener_ok(uid: int, t: Dictionary, ev: Dictionary) -> bool:
	var scope: String = t.get("scope", "self")
	# Domain Tesseract - Race, BEAST: "Both players cannot activate Unit Effects": no Unit's triggered effect is
	# activated (On Summon, On Leave, start of turn...) while one is active.
	if is_unit(uid) and not domain_lockers("unit_effects").is_empty():
		return false
	# Domain Tesseract - Race, DRAGON: "Both players cannot activate Powers" covers playing a Power AND its effect, so
	# no Power's triggered effect is activated either. Ongoing (passive) Power effects still apply.
	if cards.has(uid) and cards[uid]["zone"] == "power" and not domain_lockers("powers").is_empty():
		return false
	var snap_debil: bool = ev.get("debilitated", false) if ev.get("self", -1) == uid else false
	if scope == "self":
		if ev.get("self", -1) != uid:
			return false
		if snap_debil:
			return false
		if on_field(uid) and is_debilitated(uid):
			return false
	else:
		if not on_field(uid) or is_debilitated(uid):
			return false
		if not cards[uid]["face_up"] and cards[uid]["zone"] == "backrow":
			return false
	var ctl: int = cards[uid]["ctl"] if on_field(uid) else ev.get("ctl", cards[uid]["owner"])
	match scope:
		"own_turn":
			if ev.get("player", -1) != ctl: return false
		"mine":
			if ev.get("ctl", -1) != ctl: return false
		"theirs":
			if ev.get("ctl", -1) == ctl: return false
	if t.has("filter"):
		var f := make_frame(uid, ctl, [], "")
		f["event"] = ev
		if not eval_cond(f, t["filter"]):
			return false
	# A trigger that summons into this column, the zone it left or beside it is not activated while that place has no
	# free zone (as column_summon_blocked does for Traps, Spells and abilities).
	var fz := make_frame(uid, ctl, [], "")
	fz["event"] = ev
	if column_summon_blocked(fz, t["ops"]):
		return false
	return true


func _flush_triggers() -> void:
	var by_player := {active: [], opp(active): []}
	for t in trigger_queue:
		by_player[t["ctl"]].append(t)
		note("trigger", t)
	trigger_queue.clear()
	# Stack is LIFO: push the opponent's group first so the active player's resolves first.
	for p in [opp(active), active]:
		if by_player[p].is_empty():
			continue
		push_frame(make_frame(-1, p, [{"op": "trigger_group", "items": by_player[p]}], "triggers"))


## True when every queued trigger is the same card's same effect on the same event and that effect
## neither refers to its own card nor asks anything (two copies of Options drawing), so asking the
## player to order them would be a choice without a difference. Effects on "self" (two Soul
## Devourers gaining Runes) still ask: a response may remove one copy between them.
func _identical_triggers(items: Array) -> bool:
	var first: Dictionary = items[0]
	var text := JSON.stringify(first["ops"])
	for word in ["\"self\"", "\"choose\"", "\"confirm\"", "\"mode\"", "\"declare_type\""]:
		if text.contains(word):
			return false
	for t in items:
		if not cards.has(t["uid"]) or cards[t["uid"]]["id"] != cards[first["uid"]]["id"]:
			return false
		if t["ops"] != first["ops"] or t["event"].get("name", "") != first["event"].get("name", "") \
				or t["event"].get("self", -1) != -1:
			return false
	return true


## Resolves a controller's simultaneous triggers in the order they choose.
func _op_trigger_group(f: Dictionary, op: Dictionary) -> int:
	var items: Array = f["vars"].get("items", op["items"].duplicate())
	f["vars"]["items"] = items
	if items.is_empty():
		return R.CONT
	var pick := 0
	var self_first := -1
	for i in items.size():
		if items[i]["event"].get("self", -1) == items[i]["uid"]:
			self_first = i
			break
	if self_first != -1:
		pick = self_first
	elif items.size() > 1 and _identical_triggers(items):
		pick = 0                          # e.g. two copies of Options: the order cannot matter
	elif items.size() > 1:
		var ans: Variant = take_answer(f)
		if ans == null:
			var opts := []
			for i in items.size():
				# What set each trigger off ("when"), and an upgrade's key, name its reacting text.
				opts.append({"v": i, "label": items[i].get("choice", items[i]["label"]), "uid": items[i]["uid"],
					"when": String(items[i]["event"].get("name", "")), "upgrade": String(items[i].get("upgrade_key", ""))})
			# The event they react to, when they all react to the same one (the unit that moved...).
			var ev := slim_event(items[0]["event"])
			var extra := {"reaction": true}
			if items.all(func(entry): return slim_event(entry["event"]) == ev):
				extra["event"] = ev
			return ask(f, f["ctl"], "order", "Which resolves first?", opts, 1, 1, false, extra)
		pick = ans[0]
	var t: Dictionary = items.pop_at(pick)
	var tops: Array = t["ops"]
	if not t.get("upgrade", false):
		# Replay (SpecialOps._op_replay): a triggered effect is an activated one.
		tops = tops + replay_op(int(t["uid"]), t["ops"])
	if t["ctl"] == active and not t.get("upgrade", false):   # an upgrade (Cursed Idol...) is not a card effect: no window
		# Triggered effects are effect activations; the opponent may respond (Energy Dispel etc.).
		var win := {"op": "window", "event": {"name": "activate", "player": t["ctl"], "card": t["uid"],
			"text": "%s effect" % GameCore.possessive(name_of(t["uid"]) if not t.get("hidden", false) else "A hidden card")}}
		if String(t["event"].get("name", "")) == "summoned":
			# A unit's On Summon effects resolve before any Trap answers them, so the regular window follows them.
			# Negating is the special case: before the effect a window offers only the Traps that negate an effect
			# (Energy Dispel); a negated effect does not happen (the unit stays), and the regular window still
			# follows. The regular window is its own frame below the effect's, so a negation (which ends the effect's
			# frame) does not skip it.
			var neg := {"op": "window", "event": win["event"].duplicate()}
			neg["event"]["negate_only"] = true
			var after: Dictionary = win["event"].duplicate()
			after["after_effect"] = true
			var post_win := {"op": "window", "event": after}
			# An optional On Summon effect is activated only once its controller chooses to use it, so the negate
			# window comes after that choice (and its target), before anything applies. Declined, it was never
			# activated: neither window opens (`needs_arm`: the regular window opens only once the negate window has
			# run, which arms it).
			neg["arm"] = true
			var gated := _gate_after_use_choice(tops, [neg, {"op": "check_negated"}])
			if gated.is_empty():
				neg.erase("arm")
			else:
				post_win["needs_arm"] = true
			var post := make_frame(t["uid"], t["ctl"], [post_win], t["label"], t["event"])
			post["hidden_src"] = t.get("hidden", false)
			post["negate_post"] = true
			push_frame(post)
			tops = gated if not gated.is_empty() else [neg, {"op": "check_negated"}] + tops
		else:
			# Likewise every other optional triggered effect ("Start of turn: you can ...") is answered once its
			# controller has chosen to use it, not before.
			var gated2 := _gate_after_use_choice(tops, [win, {"op": "check_negated"}])
			tops = gated2 if not gated2.is_empty() else [win, {"op": "check_negated"}] + tops
	var tf := make_frame(t["uid"], t["ctl"], tops, t["label"], t["event"])
	tf["reaction"] = true   # its decision to be used is a reaction prompt (ask)
	tf["react_when"] = String(t["event"].get("name", ""))
	tf["react_upgrade"] = String(t.get("upgrade_key", ""))
	if t.get("hidden", false):
		tf["hidden_src"] = true
		add_log("Trigger: %s." % HIDDEN_EFFECT, {int(t["ctl"]): "Trigger: %s." % t["label"]})
	else:
		add_log("Trigger: %s." % t["label"])
	if not fx_pos(t["uid"]).is_empty():
		add_fx({"k": "trigger", "at": fx_pos(t["uid"])})
	push_frame(tf)
	return R.STAY if not items.is_empty() else R.CONT


## The ops that resolve effect `ops` of card `uid` once more while its Replay upgrade is unused (SpecialOps), else [].
func replay_op(_uid: int, _ops: Array) -> Array:
	return []


## Ops a triggered effect may run before its controller's decision to use it: checks and selections that change
## nothing and ask nothing (a Tag Team's column check, "is a Fusion possible", a selection into a variable).
const PRE_USE_OPS := ["require", "fusion_possible", "all", "let"]


## `ops` of an optional triggered effect with `window_ops` (its response window and negation check) placed right after
## the effect's own decision to be used: a Yes/No "confirm", or an optional "choose" (its target pick, Skip
## declining). Only checks (PRE_USE_OPS) may come before that decision, and an "if" is looked into (each branch gated
## alike; a branch with no decision gets the window first; an empty one none). A "use_gate" after an optional choose
## skips `window_ops` when nothing was chosen (declined). Returns [] when the effect is not optional (the window then
## goes first).
func _gate_after_use_choice(ops: Array, window_ops: Array) -> Array:
	for i in ops.size():
		var op: Dictionary = ops[i]
		var kind := String(op["op"])
		if kind == "confirm" or (kind == "choose" and op.get("optional", false)):
			var gate := {"op": "use_gate", "skip": window_ops.size()}
			if kind == "choose":
				gate["var"] = String(op["as"])
			return ops.slice(0, i + 1) + [gate] + _dup_ops(window_ops) + ops.slice(i + 1)
		if kind == "if":
			var branches := {}
			var any := false
			for b in ["then", "else"]:
				var src: Array = op.get(b, [])
				var g := _gate_after_use_choice(src, window_ops)
				any = any or not g.is_empty()
				branches[b] = g if not g.is_empty() else (_dup_ops(window_ops) + src if not src.is_empty() else [])
			if not any:
				return []
			var o2: Dictionary = op.duplicate()
			o2["then"] = branches["then"]
			o2["else"] = branches["else"]
			return ops.slice(0, i) + [o2] + ops.slice(i + 1)
		if not (kind in PRE_USE_OPS):
			return []
	return []


## Copies of window ops (each placement gets its own dictionaries; frames are deep-copied for the bot anyway).
static func _dup_ops(ops: Array) -> Array:
	return ops.map(func(o): return (o as Dictionary).duplicate(true))


## After an optional triggered effect's choice to be used. Nothing chosen (declined, or nothing to choose): the effect
## was not activated, so its response window and negation check (`skip` ops) are skipped.
func _op_use_gate(f: Dictionary, op: Dictionary) -> int:
	if op.has("var") and refs(f, "$" + String(op["var"])).is_empty():
		f["pc"] += int(op["skip"])
	return R.CONT


## The regular (after the effect) window frame of the On Summon effect resolving in frame `f` (pushed right below it
## by _op_trigger_group): armed once the effect was used, so it then opens.
func _arm_post_window(f: Dictionary) -> void:
	for i in range(stack.size() - 1, 0, -1):
		if is_same(stack[i], f):
			var below: Dictionary = stack[i - 1]
			if below.get("negate_post", false) and int(below["src"]) == int(f["src"]):
				below["vars"]["armed"] = true
			return


# ---------------------------------------------------------------- response windows (Traps)

## Trap owners respond to an event. Repeats until the owner passes or no traps remain.
func _op_window(f: Dictionary, op: Dictionary) -> int:
	var ev: Dictionary = op["event"]
	var responder := opp(active)
	if winner != -1:
		return R.END
	if op.get("arm", false):
		_arm_post_window(f)   # the effect was used, so its regular window follows
	if op.get("needs_arm", false) and not f["vars"].get("armed", false):
		return R.CONT   # an optional effect its controller declined was never activated
	var used: Array = f["vars"].get("used", [])
	f["vars"]["used"] = used
	if f["vars"].get("passed", false):
		return R.CONT
	if ev.get("player", -1) == responder:
		return R.CONT
	if passing_traps(responder):
		return R.CONT   # they skipped Traps for the rest of this turn
	var prompts := trap_prompt_mode(responder)
	if prompts == TRAP_PROMPT_OFF:
		return R.CONT   # their toggle is off; never asked
	var eligible := []
	var concealed := false   # any face-down card that could plausibly be a Trap
	var concealed_cols := []   # columns of those not already used in this window
	for uid in backrow_cards(responder):
		if not is_face_up(uid) and cards[uid]["set_turn"] != turn:
			concealed = true
			if not (uid in used):
				concealed_cols.append(int(cards[uid]["slot"]))
		if category(uid) != "trap" or uid in used:
			continue
		if cards[uid]["set_turn"] == turn:
			continue
		if _trap_eligible(uid, responder, ev):
			eligible.append(uid)
	# Do Not Open Box: a set card of the responder destroyed by this very event has left the Field, but a Trap that
	# answers its own destruction still responds from its last zone.
	var gone := _destroyed_set_card(ev, responder)
	if gone != -1 and not (gone in used):
		if not ev.get("was_public", true):
			concealed = true   # it was face down, so it could have been any card
			concealed_cols.append(int(ev.get("slot", -1)))
		if category(gone) == "trap" and _trap_eligible(gone, responder, ev):
			eligible.append(gone)
	# Opening the window only when a Trap is eligible tells the opponent so. With the match config's
	# hidden_response_windows (off by default) the responder is asked whenever they hold a face-down card, and simply
	# passes when nothing can respond.
	var always: bool = config.get("hidden_response_windows", false)
	if prompts == TRAP_PROMPT_ALWAYS:
		# Asked while an unused face-down card is left and some Trap of the game could answer this event there, so
		# whether one of theirs can (even after a Trap was used in this window) never shows. Both tests use public
		# information only.
		if eligible.is_empty() and (concealed_cols.is_empty() or not trap_window_plausible(responder, ev, concealed_cols)):
			return R.CONT
	elif eligible.is_empty() and (not always or not concealed or not used.is_empty()):
		return R.CONT
	var ans: Variant = take_answer(f)
	if ans == null:
		# Skip stays the first option: the default answer of simulations and automatic recovery.
		var opts := [{"v": TRAP_V_SKIP, "label": TRAP_SKIP if not eligible.is_empty() else TRAP_SKIP_NONE},
			{"v": TRAP_V_PASS_TURN, "label": TRAP_PASS_TURN}]
		for uid in eligible:
			opts.append(card_option(uid, "Activate " + name_of(uid)))
		return ask(f, responder, "trap_response", "Respond to: %s" % ev.get("text", ev["name"]), opts, 1, 1, false, {"event": ev})
	var choice: int = ans[0]
	if choice == TRAP_V_PASS_TURN:
		players[responder]["trap_pass_turn"] = turn
		add_log("", {responder: "You skip Traps for the rest of this turn."})
		f["vars"]["passed"] = true
		return R.CONT
	if choice == TRAP_V_SKIP:
		f["vars"]["passed"] = true
		return R.CONT
	used.append(choice)
	activate_trap(choice, responder, ev)
	return R.STAY


## The set card of player p that the "st_destroyed" event `ev` destroyed, when it was set before this
## turn and not activated (a Trap may then answer its own destruction), else -1.
func _destroyed_set_card(ev: Dictionary, p: int) -> int:
	if String(ev.get("name", "")) != "st_destroyed" or int(ev.get("ctl", -1)) != p:
		return -1
	var uid: int = int(ev.get("self", -1))
	if not cards.has(uid) or on_field(uid) or not ev.get("was_set", false) or int(ev.get("set_turn", turn)) == turn:
		return -1
	return uid


## The Trap entries of every card in the game (CardScripts "trap"), read once.
static var _pool_traps: Array = []


## Reads _pool_traps (once; put in place whole, as another thread may read it meanwhile).
static func fill_pool_traps() -> void:
	if not _pool_traps.is_empty():
		return
	CardDB.ensure_loaded()
	var traps := []
	for card_def in CardDB.all():
		var trap: Dictionary = CardScripts.get_entry(int(card_def["id"])).get("trap", {})
		if String(card_def.get("category", "")) == "trap" and not trap.is_empty():
			traps.append(trap)
	_pool_traps = traps


## Fills every table the rules fill on first use. Called before several threads play matches at once (BotRace, BotPlayer).
static func fill_shared_tables() -> void:
	CardDB.ensure_loaded()
	CardDB.catalogue_rank()
	CardDB.transformation_base(int(CardDB.all()[0]["id"]))
	CardScripts.get_entry(0)
	CardUpgrades.keys()
	fill_pool_traps()


## True when some Trap of the whole card pool, set face-down in one of `cols` by player p, could answer event `ev` by
## its timing and public conditions (who acted, the column, a Power or an effect, how a card was destroyed). Its own
## state conditions ("cond", cost, Debilitate) are not asked: they depend on which card it is. Uses no hidden
## information, so a hidden-window prompt built on it reveals nothing; it only spares prompts no Trap could ever
## answer.
func trap_window_plausible(p: int, ev: Dictionary, cols: Array) -> bool:
	fill_pool_traps()
	for trap in _pool_traps:
		var whens: Array = trap["when"] if trap["when"] is Array else [trap["when"]]
		if not (ev["name"] in whens):
			continue
		if ev.get("negate_only", false) and not trap.get("negates", false):
			continue
		if ev.get("after_effect", false) and trap.get("negates", false):
			continue
		match String(ev["name"]):
			"attack":
				if ev["player"] == p: continue
				if trap.get("attacker_column", false) and not (int(ev.get("attacker_column", -9)) in cols): continue
			"summon":
				if ev["player"] == p: continue
			"activate":
				if ev["player"] == p: continue
				if trap.get("power_only", false) and (not cards.has(ev.get("card", -1)) or category(ev["card"]) != "power"): continue
				if trap.get("spell_only", false) and (not cards.has(ev.get("card", -1)) or category(ev["card"]) != "spell"): continue
				if trap.get("effect_only", false) and ev.get("play", false): continue
			"destroyed":
				if ev["ctl"] != p: continue
				if trap.get("by_effect", false) and ev["cause"] != "effect": continue
				if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): continue
			"st_destroyed":
				if trap.get("own_only", false) and int(ev.get("ctl", -1)) != p: continue
				if trap.get("self_destroyed", false):
					if ev["ctl"] != p or not ev.get("was_set", false) or not (int(ev.get("slot", -9)) in cols): continue
					if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): continue
			"st_revealed":
				if trap.get("own_only", false) and int(ev.get("ctl", -1)) != p: continue
				if trap.get("self_revealed", false):
					if ev["ctl"] != p or not (int(ev.get("slot", -9)) in cols): continue
					if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): continue
			"st_would_destroy":
				if int(ev.get("ctl", -1)) != p: continue
		return true
	return false


## Player p's Trap response prompt mode (TRAP_PROMPT_*; "eligible" for an unknown value).
func trap_prompt_mode(p: int) -> String:
	var mode := String(players[p].get("trap_prompts", TRAP_PROMPT_ELIGIBLE))
	return mode if mode in TRAP_PROMPT_MODES else TRAP_PROMPT_ELIGIBLE


## Sets player p's Trap response prompt mode. Turning prompts off while p's own response prompt is open answers it
## with Skip, so nobody waits on a prompt its player chose not to see.
func set_trap_prompts(p: int, mode: String) -> String:
	if not (mode in TRAP_PROMPT_MODES):
		return "Unknown Trap prompt setting."
	players[p]["trap_prompts"] = mode
	if mode == TRAP_PROMPT_OFF and not pending.is_empty() and pending["player"] == p and pending["kind"] == "trap_response":
		return answer_choice(p, int(pending["id"]), [TRAP_V_SKIP])
	return ""


## True while player p has chosen "Skip for the rest of this turn" (no Trap window is opened for them until the turn
## ends).
func passing_traps(p: int) -> bool:
	return int(players[p].get("trap_pass_turn", -1)) == turn


func _trap_eligible(uid: int, p: int, ev: Dictionary) -> bool:
	var trap: Dictionary = script_of(uid).get("trap", {})
	if trap.is_empty():
		return false
	var whens: Array = trap["when"] if trap["when"] is Array else [trap["when"]]
	if not (ev["name"] in whens):
		return false
	# The negate window before an opponent's On Summon effect offers only the Traps that can negate an effect
	# (`negates`).
	if ev.get("negate_only", false) and not trap.get("negates", false):
		return false
	# A Trap that negates answers an On Summon effect once, in that early window, where it offers all its choices
	# (Energy Dispel: negate or destroy); it is not offered again after the effect.
	if ev.get("after_effect", false) and trap.get("negates", false):
		return false
	if current_cost(uid) < 0:
		return false
	if is_debilitated(uid):
		return false
	# Domain Tesseract - Race, WARRIOR: "Both players cannot set or activate Traps."
	if category(uid) == "trap" and not domain_lockers("traps").is_empty():
		return false
	var f := make_frame(uid, p, [], "")
	f["event"] = ev
	match ev["name"]:
		"attack":
			if ev["player"] == p: return false
			# An attack declared by an opponent's unit in this Trap's column, whatever its target. Column i of one
			# side faces column i of the other (GameBoardView draws both sides' columns in the same order).
			if trap.get("attacker_column", false):
				if int(ev.get("attacker_column", -9)) != cards[uid]["slot"]: return false
			if trap.get("target_column", false):
				var tu: int = int(ev.get("target", -1))
				if tu == -1 or not cards.has(tu) or not unit_on_field(tu) or column_of(tu) != int(cards[uid]["slot"]): return false
		"summon":
			if ev["player"] == p: return false
			# Energy Capture: of the summons, only an Arcane Summon.
			if trap.get("arcane_summon_only", false) and (not cards.has(int(ev.get("card", -1))) or category(int(ev["card"])) != "arcane"): return false
			# Spirit Capture Jar: only the Summon of a Unit of this category ("a Spirit Unit").
			if trap.has("summon_category") and (not cards.has(int(ev.get("card", -1))) or category(int(ev["card"])) != String(trap["summon_category"])): return false
			# Trap Holes: only a Summon in this Trap's column (column i faces column i).
			if trap.get("summon_column", false):
				var sc: int = int(ev.get("card", -1))
				if not cards.has(sc) or not unit_on_field(sc) or column_of(sc) != int(cards[uid]["slot"]): return false
		"activate":
			if ev["player"] == p: return false
			if trap.get("power_only", false) and category(ev["card"]) != "power": return false
			# Spell Nullification: "If your opponent activates a Spell".
			if trap.get("spell_only", false) and (not cards.has(int(ev.get("card", -1))) or category(int(ev["card"])) != "spell"): return false
			if trap.get("effect_only", false) and ev.get("play", false): return false
		"destroyed":
			if ev["ctl"] != p: return false
			if trap.get("by_effect", false) and ev["cause"] != "effect": return false
			if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): return false
		"rune_applied":
			# Energy Capture: "If your opponent applies a Rune".
			if int(ev.get("player", -1)) == p: return false
		"card_destroyed":
			# Shared Fate: any card of the responder (Unit, Spell, Trap or Power).
			if int(ev.get("ctl", -1)) != p or int(ev.get("self", -1)) == uid: return false
			if trap.get("by_effect", false) and ev["cause"] != "effect": return false
			if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): return false
		"st_destroyed":
			# Counter Transmutation (`own_only`) answers its controller's Spell/Trap. Do Not Open Box answers only its
			# own destruction while set, by the opponent.
			if trap.get("own_only", false) and int(ev.get("ctl", -1)) != p: return false
			if trap.get("self_destroyed", false):
				if int(ev.get("self", -1)) != uid or _destroyed_set_card(ev, p) != uid: return false
				if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): return false
			elif int(ev.get("self", -1)) == uid:
				return false
		"st_revealed":
			# EffectOps._queue_revealed: Counter Transmutation answers its controller's Spell/Trap turned face up by
			# Reveal, itself included (it is still set, so it can answer its own Reveal). Do Not Open Box answers only
			# its own Reveal, by the opponent (`self_revealed`).
			if trap.get("own_only", false) and int(ev.get("ctl", -1)) != p: return false
			if trap.get("self_revealed", false):
				if int(ev.get("self", -1)) != uid: return false
				if trap.get("by_opponent", false) and ev.get("by_player", -1) != opp(p): return false
		"st_would_destroy":
			# Mithral Dome: an opponent's effect is about to destroy this player's Spell/Trap/Power (another card than
			# the Dome itself).
			if int(ev.get("ctl", -1)) != p or int(ev.get("player", -1)) == p: return false
			if ev.get("victims", []).filter(func(v): return int(v) != uid).is_empty(): return false
	if trap.has("cond") and not eval_cond(f, trap["cond"]):
		return false
	if column_summon_blocked(f, trap["ops"]):
		return false
	# A Trap whose effect opens with a target choice is only offered when that choice has a legal target.
	# `needs_target` extends the check to a later or optional choice.
	for op in trap["ops"]:
		if op["op"] == "choose":
			if trap.get("needs_target", false) or not op.get("optional", false):
				return not select(f, op["sel"]).is_empty()
			break
		# An effect on "all" matching units (Trap Hole of Spikes with no 10-ATK unit in its column, ...) needs at
		# least one.
		if op["op"] == "all":
			return not select(f, op["sel"]).is_empty()
		if not trap.get("needs_target", false) and not (op["op"] in ["cost_perm"]):
			break
	return true


## Free zones for a summon placed "column" (the source's column), "orig" (the zone it left) or
## "beside" (a free zone of the controller adjacent to the source unit, Akiramari 146) by frame f.
func placement_slots(f: Dictionary, zone: String) -> Array:
	var p: int = f["ctl"]
	match zone:
		"beside":
			var src: int = f["src"]
			if not unit_on_field(src) or cards[src]["ctl"] != p:
				return []
			return adjacent_slots(cards[src]["slot"]).filter(func(s): return players[p]["units"][s] == -1)
		"column":
			var col: int = f["vars"].get("column", _col_any(f["src"]) if on_field(f["src"]) else f["event"].get("column", 0))
			return [col, behind_slot(col)].filter(func(s): return players[p]["units"][s] == -1)
		"orig":
			var o: int = f["event"].get("orig_slot", cards[f["src"]]["orig_slot"])
			return [o] if o >= 0 and players[p]["units"][o] == -1 else []
	return []


## True when a top-level summon into "column"/"orig" has no free zone, so the Trap is not
## offered and the Spell/ability is refused before anything is paid.
func column_summon_blocked(f: Dictionary, ops: Array) -> bool:
	for op in ops:
		if op["op"] == "summon" and op.get("place", "any") in ["column", "orig", "beside"] and placement_slots(f, op["place"]).is_empty():
			return true
	return false


## Flips Trap uid face up for player p and queues its effect for event ev.
func activate_trap(uid: int, p: int, ev: Dictionary) -> void:
	if on_field(uid):
		cards[uid]["face_up"] = true      # a Trap answering its own destruction is already in a pile
	add_log("%s activates Trap %s." % [pname(p), name_of(uid)])
	add_fx({"k": "spotlight", "p": p, "id": d(uid)["id"], "how": "trap", "at": fx_pos(uid)})
	emit("trap_activated", {"player": p, "card": uid})
	note("trap", {"uid": uid, "p": p})
	var trap: Dictionary = script_of(uid)["trap"]
	var ops: Array = trap["ops"].duplicate()
	ops += replay_op(uid, trap["ops"])   # Replay: its effect once more
	# A resolved Trap is "played": its play-time upgrades fire after its own effect (SpecialOps.fire_play_upgrades).
	ops.append({"op": "upgrades", "target": uid, "p": p})
	ops.append({"op": "finish_card", "target": "self"})
	push_frame(make_frame(uid, p, ops, name_of(uid), ev))


## "This Unit cannot be Tributed or Sacrificed" (the Gods, Zadus, The Great Leviathan): such a card is never a Fusion,
## Arcane or Spirit material (from the Field, Hand or Spent) and is never sacrificed (the sacrifice action or an
## effect). Read from the card itself wherever it is (has_flag_raw), so it also holds in Spent.
func cannot_be_tributed(uid: int) -> bool:
	return cards.has(uid) and has_flag_raw(uid, "no_tribute")


## Script flags that apply regardless of zone (e.g. "if sent from Field to Spent"). Every Spirit Unit is Exhausted
## whenever it leaves the Field.
func has_flag_raw(uid: int, flag: String) -> bool:
	if flag == "exhaust_on_spent" and category(uid) == "spirit":
		return true
	return script_of(uid).get("flags", []).has(flag)


# ---------------------------------------------------------------- leaving Field and destruction

## Moves a field card to a pile, snapshotting it first. Returns the snapshot.
func _leave_field(uid: int, dest: String) -> Dictionary:
	var snap := snapshot(uid)
	if dest == "spent" and has_flag_raw(uid, "exhaust_on_spent"):
		dest = "exhaust"
	move_to_pile(uid, dest)
	return snap


## Last-known state of a card before it leaves the Field.
func snapshot(uid: int) -> Dictionary:
	var inst: Dictionary = cards[uid]
	var s := inst.duplicate(true)
	if inst["zone"] == "unit":
		s["atk_now"] = atk_of(uid)
		s["def_now"] = def_of(uid)
		s["type_now"] = unit_type(uid)
		s["race_now"] = unit_race(uid)
	return s


## Destroys a field card (or a Spell resolving in limbo, for Energy Dispel). Handles replacement (Man's Best Friend),
## protection flags and Shield. Returns true if the card was destroyed.
## battle_vs: the other combatant's state captured before either unit was destroyed ({"atk", "type", "debilitated"}),
## so simultaneous destruction reads consistent values.
## guard: the Man's Best Friend its controller chose to use for this unit (ask_guards), -1 for none: it is optional,
## so destroy() never uses one it was not given.
func destroy(uid: int, cause: String, by_uid: int, by_player: int, battle_vs: Dictionary = {}, guard: int = -1) -> bool:
	if not on_field(uid) and not (cards.has(uid) and cards[uid]["zone"] == "limbo"):
		return false
	var inst: Dictionary = cards[uid]
	# The standing protections (destroy_block): the stopped destruction fizzles on the card (fizzle_fx).
	match destroy_block(uid):
		DESTROY_BLOCK_SNOW_TIGER:
			var lab := public_label(uid)
			add_log("%s cannot be destroyed (Snow Tiger Paladin)." % (lab.substr(0, 1).to_upper() + lab.substr(1)))
			fizzle_fx(uid, "protected")
			return false
		DESTROY_BLOCK_TIGER_MAGE:
			add_log("%s cannot be destroyed (Tiger Mage)." % name_of(uid))
			fizzle_fx(uid, "protected")
			return false
		DESTROY_BLOCK_INDESTRUCTIBLE:
			add_log("%s cannot be destroyed." % name_of(uid))
			fizzle_fx(uid, "protected")
			return false
	if inst["zone"] == "unit":
		var immune := battle_immunity(uid, cause, battle_vs)
		if immune != "":
			add_log(immune)
			fizzle_fx(uid, "immune")   # the battle's destruction fizzles on the unit
			return false
		_guardian_replacement(uid, guard)
		if status_count(uid, "eternal") > 0:
			add_log("Shield prevents the destruction of %s (Shield -1)." % name_of(uid))
			# The Shield takes the hit on screen. Presentation only: a ward event (as a Cleanse / Curse prevention)
			# "by" Shield on its log line, sent before the decrement so its last stack's expiry follows.
			var spos := fx_pos(uid)
			if not spos.is_empty():
				add_fx({"k": "status_blocked", "at": spos, "s": "destroy", "n": 1, "by": "eternal", "used": true,
					"left": status_count(uid, "eternal") - 1})
			decrement_status(uid, "eternal")
			return false
	# Magic Shield: "First time this card would be Destroyed, it is not." After every rule that already saves it
	# (immunity, Shield, a Man's Best Friend), so the upgrade is spent only when it is the save. Not against the
	# card's own effect ("Destroy this Unit: ..." is a cost or the effect's point, not a threat).
	if by_uid != uid and upgrade_ready(uid, CardUpgrades.MAGIC_SHIELD):
		var shown := is_public_card(uid)
		upgrade_fire(uid, CardUpgrades.MAGIC_SHIELD, int(inst["ctl"]), shown)
		var lab2 := public_label(uid)
		add_log("%s is not destroyed (%s)." % [lab2.substr(0, 1).to_upper() + lab2.substr(1), CardUpgrades.display_name(CardUpgrades.MAGIC_SHIELD)])
		return false
	var p: int = inst["ctl"]
	var label := public_label(uid)
	var was_unit: bool = inst["zone"] == "unit"
	var was_spell_trap: bool = category(uid) in ["spell", "trap"]
	var snap := snapshot(uid)
	var debil := is_debilitated(uid)
	var dpos := fx_pos(uid)
	# Presentation identity: only a card everyone can see (a unit or a face-up card) is named.
	var pub_id: int = int(d(uid)["id"]) if was_unit or is_face_up(uid) else -1
	var pub_stance: String = String(inst.get("stance", "atk"))
	var dest := "spent"
	if has_flag_raw(uid, "exhaust_on_spent"):
		dest = "exhaust"
	move_to_pile(uid, dest)
	dest = String(cards[uid]["zone"])     # Dimension Traveller may have sent it to Spent instead of Exhaust
	# A hidden card's label ("a set Spell/Trap") starts the sentence, so it is capitalised.
	add_log("%s is destroyed%s." % [label.substr(0, 1).to_upper() + label.substr(1), " by battle" if cause == "battle" else ""])
	if not dpos.is_empty():               # a resolving Spell (limbo) has no board position
		var dfx := {"k": "destroy", "at": dpos, "cause": cause, "dest": dest}
		if pub_id >= 0:
			dfx["id"] = pub_id
			if was_unit:
				dfx["stance"] = pub_stance
		add_fx(dfx)
	var ev := {"self": uid, "ctl": p, "cause": cause, "by": by_uid, "by_player": by_player,
		"snapshot": snap, "debilitated": debil, "was_unit": was_unit, "player": active,
		"text": "%s destroyed" % label, "type": snap.get("type_now", ""), "orig_slot": snap["slot"]}
	emit("destroyed", ev)
	if was_unit:
		if by_player != -1 and by_player != p:
			# `battle_damage`: the Damage the destroyed unit's controller takes from this battle (BattleOps._op_battle;
			# 0 for an effect), read by Reaper Crab (233).
			emit("destroyed_opp_unit", {"self": by_uid, "victim": uid, "ctl": by_player, "cause": cause, "player": active,
				"debilitated": battle_vs.get("debilitated", false), "battle_damage": int(battle_vs.get("dmg", 0))})
		emit("unit_destroyed", {"victim": uid, "ctl": p, "type": snap.get("type_now", ""), "cause": cause, "player": active, "by": by_uid})
		window_queue.append({"name": "destroyed", "self": uid, "ctl": p, "cause": cause, "by_player": by_player,
			"by": by_uid, "player": active, "text": "%s destroyed" % label})
		# Dead Mans Switch: "First time this Unit is Destroyed, Destroy the Attacking Unit": destroyed by battle as
		# the attacked Unit (the attacker is the active player's). The attacker gone by then (a tie destroys both),
		# the switch has nothing to destroy and stays unused (_op_upgrade_fire `needs`).
		if cause == "battle" and p != active and by_uid != -1 and cards.has(by_uid) and int(cards[by_uid]["ctl"]) == active \
				and upgrade_ready(uid, CardUpgrades.DEAD_MANS_SWITCH):
			_queue_upgrade(uid, p, CardUpgrades.DEAD_MANS_SWITCH, [
				{"op": "upgrade_fire", "key": CardUpgrades.DEAD_MANS_SWITCH, "target": uid, "needs": by_uid},
				{"op": "destroy", "target": by_uid}], {"self": uid, "ctl": p, "player": active, "attacker": by_uid})
	# Shared Fate: "If your card is Destroyed by an Effect" (any card on the Field).
	window_queue.append({"name": "card_destroyed", "self": uid, "ctl": p, "cause": cause, "by_player": by_player,
		"by": by_uid, "player": active, "text": "%s destroyed" % label})
	if was_spell_trap:
		# Counter Transmutation responds to a destroyed Spell/Trap. Named only when it was public: a set card that was
		# destroyed face down stays unnamed. was_set / set_turn / column: a set Trap answering its own destruction (Do
		# Not Open Box) resolves from the zone it left.
		window_queue.append({"name": "st_destroyed", "self": uid, "ctl": p, "cause": cause, "by_player": by_player,
			"by": by_uid, "player": active, "text": "%s destroyed" % label, "slot": snap["slot"],
			"was_public": label != "a set Spell/Trap", "was_set": snap["zone"] == "backrow" and not snap["face_up"],
			"set_turn": int(snap.get("set_turn", -1)), "column": snap["slot"] if snap["zone"] == "backrow" else -1})
	return true


## The number of fizzle events written (presentation bookkeeping only: lets an op tell whether destroy() already showed one).
var fizzle_n := 0
## destroy_block() results: which standing protection stops every destruction of a card.
const DESTROY_BLOCK_SNOW_TIGER := "snow_tiger"
const DESTROY_BLOCK_TIGER_MAGE := "tiger_mage"
const DESTROY_BLOCK_INDESTRUCTIBLE := "indestructible"


## The standing protection that stops any destruction of Field card `uid` right now, by any cause, or "" when there is
## none: Snow Tiger Paladin (190: while one is Protected by a Unit, its controller's Traps on the Field, set or face
## up, cannot be Destroyed), Tiger Mage (223: the same for Powers) and Shameful Regret (232: "This Power cannot be
## Destroyed."). destroy() and the targeting (destroyable_for) both read it, so a choice never offers what the
## destruction would refuse. Not here: what only absorbs one destruction (Shield, Magic Shield, a Man's Best Friend:
## destroying is still the way to use them up), battle-only immunities (battle_immunity) and Mithral Dome (a set
## Trap's hidden answer).
func destroy_block(uid: int) -> String:
	if not cards.has(uid):
		return ""
	var inst: Dictionary = cards[uid]
	if inst["zone"] == "backrow" and category(uid) == "trap" and snow_tiger_active(int(inst["ctl"]), "protected"):
		return DESTROY_BLOCK_SNOW_TIGER
	if inst["zone"] == "power" and tiger_mage_active(int(inst["ctl"]), "protected"):
		return DESTROY_BLOCK_TIGER_MAGE
	if inst["zone"] == "power" and has_flag(uid, "indestructible"):
		return DESTROY_BLOCK_INDESTRUCTIBLE
	return ""


## Whether a choice of player `viewer` that feeds a destroy may offer card `uid` (the selector's "destroyable" flag).
## Not when it cannot be destroyed (destroy_block) and `viewer` can see that: a set Trap's protection is not visible
## to its opponent, who does not know the set card is a Trap, so it stays on offer to them (and fizzles if chosen)
## rather than giving its identity away.
func destroyable_for(uid: int, viewer: int) -> bool:
	if destroy_block(uid) == "":
		return true
	return cards[uid]["zone"] == "backrow" and not is_face_up(uid) and int(cards[uid]["ctl"]) != viewer


## The public presentation event of a resolution that was stopped, {"k": "fizzle", "at": the board position of the
## card it fizzles on ({} when it is not on the Field), "p": that card's controller (or `p`), "why"}. `why`:
## "protected" (a destruction a protection refused), "immune" (a battle's destruction a unit is immune to), "dome"
## (Mithral Dome saved the card), "negated" (the effect was negated), "attack" (a declared attack that does not
## resolve), "gone" (its target left the Field first), "no_target" (it found nothing to act on), "fusion" (its Fusion
## materials were gone). Positions only, never identities. One per stopped resolution (per card it stops on).
func fizzle_fx(uid: int, why: String, p: int = -1) -> void:
	fizzle_n += 1
	var fx := {"k": "fizzle", "at": fx_pos(uid), "why": why}
	if cards.has(uid) and on_field(uid):
		p = int(cards[uid]["ctl"])
	if p >= 0:
		fx["p"] = p
	add_fx(fx)


## Why unit `uid` cannot be destroyed by this battle (`cause` "battle", `battle_vs` the other combatant as in
## destroy()): the log line, or "" when it can be.
func battle_immunity(uid: int, cause: String, battle_vs: Dictionary) -> String:
	if cause != "battle" or battle_vs.is_empty():
		return ""
	if has_flag(uid, "battle_immune_high_atk") and battle_vs["atk"] >= CardScripts.HIGH_ATK_IMMUNE:
		return "%s cannot be destroyed by battle with a unit of %d+ ATK." % [name_of(uid), CardScripts.HIGH_ATK_IMMUNE]
	# Parasitic Carnivore Plant: "cannot be Destroyed by Battle with an Earth Unit".
	if has_flag(uid, "battle_immune_earth") and battle_vs["type"] == "Earth":
		return "%s cannot be destroyed by battle with an Earth unit." % name_of(uid)
	return ""


# ---------------------------------------------------------------- Man's Best Friend

## Option values of the Man's Best Friend prompt (ask_guards).
const GUARD_YES := 1
const GUARD_NO := 0


## Man's Best Friend (73, flag `warrior_guard`): "If your Warrior Unit in this Column would be Destroyed: you can
## Exhaust this Unit to apply 1 Shield to that Unit". The Man's Best Friend that could save unit `uid` from being
## destroyed now (`cause`, `battle_vs` as destroy()), or -1: a Warrior on the Field that this destruction can reach,
## with a Man's Best Friend of its controller in its Column. Only one on the Field with its effect not suppressed can
## offer; a Column holds two units per side, so there is at most one. A Warrior with a Shield is still offered, and so
## is one that cannot receive it (Curse): Exhausting the guard is the cost, paid even if the Shield fails.
func guard_for(uid: int, cause: String = "effect", battle_vs: Dictionary = {}) -> int:
	if not unit_on_field(uid) or unit_race(uid) != "Warrior" or battle_immunity(uid, cause, battle_vs) != "":
		return -1
	for g in field_units(cards[uid]["ctl"]):
		if g != uid and has_flag(g, "warrior_guard") and column_of(g) == column_of(uid):
			return g
	return -1


## Before the current op of frame `f` destroys the units `victims` (`vs`: unit -> battle_vs for a battle), the
## controller of each one a Man's Best Friend could save (guard_for) is asked, one at a time in `victims` order,
## whether to use it: a Yes/No "confirm" prompt whose source is the Man's Best Friend (pending "guard": its uid,
## "victim": the Warrior). Nothing is destroyed before every answer is in, so the op re-runs from its start on each
## answer (it must have done nothing yet). The answers are kept in the frame (`_guard`: victim -> the Man's Best
## Friend to use, or -1; `_guard_q`: the open question), so a bot look-ahead copy or a replayed command stream reaches
## the same state. Returns R.WAIT while a prompt is open, else R.CONT; the op then takes the answers with
## take_guards().
func ask_guards(f: Dictionary, victims: Array, cause: String, vs: Dictionary = {}) -> int:
	var dec: Dictionary = f["vars"].get("_guard", {})
	if f["vars"].has("_guard_q"):
		var q: Array = f["vars"]["_guard_q"]
		var ans: Variant = take_answer(f)
		if ans != null:
			f["vars"].erase("_guard_q")
			var use := int(ans[0]) == GUARD_YES
			dec[int(q[0])] = int(q[1]) if use else -1
			if not use:
				add_log("%s does not use %s." % [pname(int(cards[q[0]]["ctl"])), name_of(q[1])])
	for v in victims:
		if dec.has(v):
			continue
		var g := guard_for(v, cause, vs.get(v, {}))
		if g == -1:
			continue
		f["vars"]["_guard"] = dec
		f["vars"]["_guard_q"] = [v, g]
		var r := ask(f, int(cards[v]["ctl"]), "confirm", "Exhaust %s to apply 1 Shield to %s?" % [name_of(g), name_of(v)],
			[{"v": GUARD_YES, "label": "Yes"}, {"v": GUARD_NO, "label": "No"}], 1, 1, false, {"guard": g, "victim": v,
			# A reaction to the Warrior about to be destroyed (the Trap-like prompt layout).
			"reaction": true, "event": {"name": "would_destroy", "self": v, "ctl": int(cards[v]["ctl"])}, "reactor": g,
			"react_when": "would_destroy", "react_upgrade": ""})
		pending["source"] = g             # the prompt is Man's Best Friend's, not the destroying effect's
		pending["label"] = name_of(g)
		return r
	f["vars"]["_guard"] = dec
	return R.CONT


## The Man's Best Friend answers ask_guards() collected for frame `f` (victim -> guard, -1 declined), cleared from the
## frame so its next destroy op asks again.
func take_guards(f: Dictionary) -> Dictionary:
	var dec: Dictionary = f["vars"].get("_guard", {})
	f["vars"].erase("_guard")
	f["vars"].erase("_guard_q")
	return dec


## Man's Best Friend `g` (the one its controller chose, ask_guards; -1 = none): if it is still on the Field guarding
## Warrior `uid`'s Column, it is Exhausted and gives the Warrior 1 Shield.
func _guardian_replacement(uid: int, g: int) -> void:
	if g == -1 or g == uid or unit_race(uid) != "Warrior" or not unit_on_field(g) \
			or int(cards[g]["ctl"]) != int(cards[uid]["ctl"]) or not has_flag(g, "warrior_guard") or column_of(g) != column_of(uid):
		return
	add_log("%s protects %s." % [name_of(g), name_of(uid)])
	apply_status(uid, "eternal", 1)
	_leave_field(g, "exhaust")
	add_log("%s is exhausted." % name_of(g))
