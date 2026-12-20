class_name SummonOps
extends BattleOps
## Placement and summoning ops: choosing a zone and stance, placing units / set cards / Powers,
## tribute, Arcane and Spirit materials, and Nimble zone moves.


# ---------------------------------------------------------------- placement

func _adjacent_free(uid: int) -> Array:
	var p: int = cards[uid]["ctl"]
	return adjacent_slots(cards[uid]["slot"]).filter(func(s): return players[p]["units"][s] == -1)


func _op_pick_slot(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = ans[0]
		return R.CONT
	var p: int = f["ctl"]
	var slots := []
	var free_after := refs(f, op["freeing"]) if op.has("freeing") else []
	match op["zone"]:
		"unit":
			slots = free_unit_slots(p)
			for m in free_after:
				if unit_on_field(m) and cards[m]["ctl"] == p:
					slots.append(cards[m]["slot"])
			# A paying unit that leaves before the summon (Seppuku, Void Basilisk) frees its zone.
			if op.get("free_src", false) and unit_on_field(f["src"]) and cards[f["src"]]["ctl"] == p and not (cards[f["src"]]["slot"] in slots):
				slots.append(cards[f["src"]]["slot"])
		"backrow": slots = free_backrow_slots(p)
		"power": slots = free_power_slots(p)
		"adjacent": slots = _adjacent_free(f["src"])
		"column", "orig", "beside": slots = placement_slots(f, op["zone"])
	slots.sort()
	if slots.is_empty():
		add_log("%s: no free zone." % f["label"])
		# The rest of the effect is skipped, but a used Spell/Trap still finishes.
		for j in range(f["pc"] + 1, f["ops"].size()):
			if f["ops"][j]["op"] == "finish_card":
				f["pc"] = j
				return R.STAY
		return R.END
	var opts := []
	for s in slots:
		var label := ""
		match op["zone"]:
			"unit", "adjacent", "column", "orig", "beside": label = "%s row, column %d" % ["Front" if slot_row(s) == 0 else "Back", slot_col(s) + 1]
			"backrow": label = "Trap/Spell zone, column %d" % (s + 1)
			"power": label = "Power zone %d" % (s + 1)
		opts.append({"v": s, "label": label, "slot": s, "zone": op["zone"]})
	# The prompt names the card being placed (a summoned Fusion unit, not the effect's source).
	# `for` is a uid or a reference ("$u": the unit Hypnotise takes).
	var placing := _placing_uid(f, op)
	var for_name: String = name_of(placing) if op.has("for") and cards.has(placing) else String(f["label"])
	# `placing` is the card being placed, so the zone arrow starts at it rather than at the effect's card (an ability
	# or Spell that summons) or a zone it left.
	return ask(f, p, "slot", "Choose a zone for %s." % for_name, opts, 1, 1, op.get("cancellable", false),
		{"placing": placing})


## The card a pick_slot op places: its `for` (a uid or a reference), else the frame's source.
func _placing_uid(f: Dictionary, op: Dictionary) -> int:
	if not op.has("for"):
		return int(f["src"])
	var r := refs(f, op["for"])
	return int(r[0]) if not r.is_empty() else int(f["src"])


## Whether player `p`, summoning now, is asked Attack or Defense: only when they could not change the stance
## afterwards (on the opponent's turn, in the Battle Phase, or in the End Phase). In their own Setup or Recovery Phase
## the unit enters in Attack stance and the player may change it with the normal stance change (see
## MatchEngine.validate).
func stance_choice_open(p: int) -> bool:
	return p != active or not (phase in [PHASE_MAIN1, PHASE_MAIN2])


## Dragon Rider: a unit that cannot be in Attack stance while protected by a Dragon, summoned into back-row `slot` of
## player p behind a Dragon, enters in Defense stance unasked.
func summon_stance_locked(unit: int, p: int, slot: int) -> bool:
	if slot < 0 or slot_row(slot) != 1 or not has_flag_raw(unit, "rider_no_attack"):
		return false
	var front: int = players[p]["units"][front_slot(slot)]
	return front != -1 and unit_race(front) == "Dragon"


## The two answers of a stance prompt (option values 0 and 1).
const STANCE_ATK_LABEL := "Attack stance"
const STANCE_DEF_LABEL := "Defense stance"


func _op_pick_stance(f: Dictionary, op: Dictionary) -> int:
	# `for`: the unit being summoned when it is not the frame's source (Fusion / special summons).
	# `slot`: the zone it is going to (a var), so a Dragon Rider behind a Dragon is never offered Attack.
	var unit: int = int(op.get("for", f["src"]))
	if op.has("slot") and summon_stance_locked(unit, f["ctl"], int(eval_num(f, op["slot"]))):
		f["vars"][op["as"]] = "def"
		return R.CONT
	if has_flag_raw(unit, "no_defense"):
		f["vars"][op["as"]] = "atk"
		return R.CONT
	# "Summon Defense" from the Hand or the Extra Deck enters in Defense stance, in the player's own Setup or Recovery
	# Phase too.
	if op.get("fixed", "") == "def":
		f["vars"][op["as"]] = "def"
		return R.CONT
	# `ask`: an effect summon (SpecialOps._op_summon, a revive) or an Extra Deck summon made in the prompt window
	# (Fusion, an Arcane Tribute picked in the tray) asks Attack or Defense in every phase; a summon command that
	# names no stance enters in Attack, unasked, in the player's own Setup or Recovery Phase (stance_choice_open).
	if op.get("fixed", "") == "atk" or (not op.get("ask", false) and not stance_choice_open(f["ctl"])):
		f["vars"][op["as"]] = "atk"
		return R.CONT
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = "atk" if ans[0] == 0 else "def"
		return R.CONT
	# `placing`: the unit being summoned, so the prompt pane can show it (as a zone prompt does).
	return ask(f, f["ctl"], "stance", "Choose a stance for %s." % name_of(unit),
		[{"v": 0, "label": STANCE_ATK_LABEL}, {"v": 1, "label": STANCE_DEF_LABEL}], 1, 1, op.get("cancellable", false),
		{"placing": unit})


func _op_place(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	_release_resolving_source(f)   # a summoning Spell/Trap is used up before the unit lands
	var uid: int = refs(f, op["target"])[0]
	var slot: int = eval_num(f, op["slot"])
	var stance: String = f["vars"].get("stance", "atk") if op.get("stance", "") is String and String(op.get("stance", "")).begins_with("$") else op.get("stance", "atk")
	if players[f["ctl"]]["units"][slot] != -1:
		var free := free_unit_slots(f["ctl"])
		if free.is_empty():
			add_log("No free zone; the summon fails.")
			_emit_tribute_events(f)       # the materials were still tributed
			return R.END
		slot = free[0]
	note("summon", {"uid": uid, "p": f["ctl"], "from": cards[uid]["zone"], "frame": f})
	# The pile the unit is summoned from, read (once) by _op_summoned (Faustian Pact).
	cards[uid]["summoned_from"] = String(cards[uid]["zone"])
	place_unit(uid, f["ctl"], slot, stance)
	add_log("%s summons %s in %s stance (%s row, column %d)." % [pname(f["ctl"]), name_of(uid),
		"Attack" if stance == "atk" else "Defense", "front" if slot_row(slot) == 0 else "back", slot_col(slot) + 1])
	# A summoned unit is face up and public: `id` lets the presentation show it even when it leaves the field again in
	# the same batch (Divine Serpents).
	add_fx({"k": "summon", "p": f["ctl"], "slot": slot, "id": d(uid)["id"], "stance": stance})
	return R.CONT


func _op_summoned(f: Dictionary, op: Dictionary) -> int:
	_emit_tribute_events(f)   # normally already done by tribute_events
	var uid: int = op["target"] if op["target"] is int else refs(f, op["target"])[0]
	if unit_on_field(uid):
		# "from": the pile it was summoned from ("extra", "hand", "spent"...; "" for a Transform, which does not move it).
		var from := String(cards[uid].get("summoned_from", ""))
		cards[uid].erase("summoned_from")
		emit("summoned", {"self": uid, "ctl": cards[uid]["ctl"], "player": cards[uid]["ctl"], "from": from})
		emit("any_summoned", {"unit": uid, "ctl": cards[uid]["ctl"], "player": cards[uid]["ctl"], "from": from})
	return R.CONT


func _op_set_card(f: Dictionary, op: Dictionary) -> int:
	var uid: int = f["src"]
	var slot: int = eval_num(f, op["slot"])
	_remove_from_zone(uid)
	var inst: Dictionary = cards[uid]
	inst["zone"] = "backrow"
	inst["slot"] = slot
	inst["ctl"] = f["ctl"]
	inst["face_up"] = false
	inst["set_turn"] = turn
	players[f["ctl"]]["backrow"][slot] = uid
	add_log("%s sets a card in column %d." % [pname(f["ctl"]), slot + 1], {f["ctl"]: "You set %s in column %d." % [name_of(uid), slot + 1]})
	add_fx({"k": "play", "p": f["ctl"], "zone": "backrow", "slot": slot})
	return R.CONT


## Counter Transmutation: put the chosen Power (from a pile) into a free Power zone, no cost paid.
func _op_put_power(f: Dictionary, op: Dictionary) -> int:
	var t := refs(f, op["target"])
	if t.is_empty() or on_field(t[0]):
		return R.CONT
	# Domain Tesseract - Race (Dragon): "Both players cannot Set or activate Powers."
	var why_dp := domain_lock_reason(int(f["ctl"]), "powers")
	if why_dp != "":
		add_log("%s cannot be activated (%s)." % [name_of(t[0]), why_dp])
		return R.CONT
	# A Power placed by an effect is "played" too, so its play-time upgrades fire.
	_splice(f, [{"op": "pick_slot", "zone": "power", "as": "pslot", "for": t[0]},
		{"op": "place_power", "slot": "$pslot", "target": t[0]},
		{"op": "played", "target": t[0]},
		{"op": "upgrades", "target": t[0], "p": f["ctl"]}])
	return R.CONT


func _op_place_power(f: Dictionary, op: Dictionary) -> int:
	var uid: int = int(op["target"]) if op.has("target") else f["src"]
	var slot: int = eval_num(f, op["slot"])
	_remove_from_zone(uid)
	var inst: Dictionary = cards[uid]
	inst["zone"] = "power"
	inst["slot"] = slot
	inst["ctl"] = f["ctl"]
	inst["face_up"] = true
	players[f["ctl"]]["powers"][slot] = uid
	add_log("%s plays Power %s." % [pname(f["ctl"]), name_of(uid)])
	if op.has("transformed_from"):
		# A Spell that became this Power (Obsessive Gratification) transforms in its zone instead of arriving.
		add_fx({"k": "transform", "at": fx_pos(uid), "from": int(op["transformed_from"]), "to": int(inst["id"])})
	else:
		add_fx({"k": "play", "p": f["ctl"], "zone": "power", "slot": slot})
	return R.CONT


## Tribute materials for a special summon. Field materials go to Spent; materials from Spent (Spirit) or the Hand are
## exhausted. All are tributed: their own "If this Unit is Tributed" effects (tribute_or_sacrifice) apply. Every
## material has left for its pile before the summoned unit lands, so its On Summon effects never see one. Those
## effects are queued here and emitted once the unit has landed (_op_tribute_events), before its On Summon: they may
## pick the summoned unit, and the materials and the summon reach the presentation in one batch.
func _op_tribute(f: Dictionary, op: Dictionary) -> int:
	f["committed"] = true
	_release_resolving_source(f)   # the Spell/Trap doing the summoning leaves first
	var p: int = f["ctl"]
	# Domain Tesseract - Type (Earth): "If you Tribute an Earth Unit: gain +1 AP". The materials of one Summon are
	# Tributed together, so the Tesseracts active as it starts count for each of them.
	var earth_ap := domain_tribute_ap(p, "Earth")
	for m in refs(f, op["target"]):
		if cannot_be_tributed(m):
			continue   # never offered as a material; never tributed either
		if earth_ap > 0 and unit_type(m) == "Earth":
			change_ap(p, earth_ap, " (an Earth unit tributed: Domain Tesseract - Earth)")
		var from: String = cards[m]["zone"]
		note("material", {"uid": m, "from": from})
		# Presentation only: where the material came from and where it goes, by summon kind.
		var mfx := {"k": "material", "p": p, "from": from, "at": fx_pos(m),
			"kind": "arcane" if op.get("arcane", false) else ("spirit" if op.get("to", "") == "exhaust" else "fusion"),
			"to": "spent" if from == "unit" and not has_flag_raw(m, "exhaust_on_spent") else "exhaust"}
		mfx.merge(fx_identity(m, [0, 1] if from == "unit" else [p]))
		if op.get("arcane", false):
			f["vars"]["runes_used"] = status_count(m, "rune")
		if from == "unit":
			var snap := _leave_field(m, "spent")
			add_log("%s tributes %s." % [pname(p), name_of(m)])
			add_fx(_material_fx_to(mfx, m))
			_queue_tribute_event(f, {"self": m, "ctl": p, "player": p, "tribute": true, "debilitated": snap["st"].get("debilitate", 0) > 0})
		elif from == "hand":
			move_to_pile(m, "exhaust")
			add_log("%s tributes a card from Hand (exhausted)." % pname(p), {p: "%s tributes %s from Hand (exhausted)." % [pname(p), name_of(m)]})
			add_fx(_material_fx_to(mfx, m))
			# Tributed unseen, from the Hand (Unstable Fusions) or Spent (a Spirit material, Void Basilisk's Fusion):
			# its own "If this Unit is Tributed" effects fire too, from Exhaust, named to its owner only (`hidden`).
			_queue_tribute_event(f, {"self": m, "ctl": p, "player": p, "tribute": true, "debilitated": false, "hidden": true})
		else:
			move_to_pile(m, "exhaust")
			add_log("%s exhausts a card from %s as material." % [pname(p), from.capitalize()],
				{p: "%s exhausts %s from %s as material." % [pname(p), name_of(m), from.capitalize()]})
			add_fx(_material_fx_to(mfx, m))
			_queue_tribute_event(f, {"self": m, "ctl": p, "player": p, "tribute": true, "debilitated": false, "hidden": true})
	if op.get("arcane", false) and d(f["src"])["cost"] == null:
		var n: int = f["vars"]["runes_used"]
		cards[f["src"]]["runes_used"] = n
	return R.CONT


## Material fx `mfx` with its pile as the material actually reached it (Dimension Traveller sends an Exhausted card
## to the bottom of Spent instead).
func _material_fx_to(mfx: Dictionary, m: int) -> Dictionary:
	if String(cards[m]["zone"]) in ["spent", "exhaust"]:
		mfx["to"] = String(cards[m]["zone"])
	return mfx


## The materials' own "If this Unit is Tributed" effects, once the summoned unit has landed: before its On Summon effects
## and the summon-response window.
func _op_tribute_events(f: Dictionary, _op: Dictionary) -> int:
	_emit_tribute_events(f)
	return R.CONT


## Queues "tribute_or_sacrifice" event `ev` in frame `f` until the summoned unit has landed (_op_tribute_events).
func _queue_tribute_event(f: Dictionary, ev: Dictionary) -> void:
	if not f["vars"].has("tribute_events"):
		f["vars"]["tribute_events"] = []
	f["vars"]["tribute_events"].append(ev)


## Emits the "tribute_or_sacrifice" events `_op_tribute` queued in frame `f` (once).
func _emit_tribute_events(f: Dictionary) -> void:
	var evs: Array = f["vars"].get("tribute_events", [])
	f["vars"].erase("tribute_events")
	for ev in evs:
		emit("tribute_or_sacrifice", ev)


func _arcane_materials(p: int, uid: int) -> Array:
	var need = extra_cost(uid)
	var out := []
	for u in field_units(p):
		# no_tribute units are never materials; a Debilitated unit can be Tributed.
		if cannot_be_tributed(u):
			continue
		var r := status_count(u, "rune")
		if (need == null and r >= 1) or (need != null and r >= need):
			out.append(u)
	return out


func _op_arcane_material(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = ans
		return R.CONT
	# Arcane Tribute: the material was chosen by starting from it.
	var preset: int = int(op.get("preset", -1))
	if preset != -1 and preset in _arcane_materials(f["ctl"], f["src"]):
		f["vars"][op["as"]] = [preset]
		return R.CONT
	var opts := []
	for u in _arcane_materials(f["ctl"], f["src"]):
		opts.append(card_option(u, "%s (%d Runes)" % [name_of(u), status_count(u, "rune")]))
	if opts.is_empty():
		return R.END
	return ask(f, f["ctl"], "select", "Choose the unit to tribute for %s." % name_of(f["src"]), opts, 1, 1, true)


## Spirit materials player p may offer: ordinary AP-cost Units in Spent (never Extra Deck units or non-Units) whose
## *current* cost is above 0. A zero-cost Unit adds nothing to an exact total, so it is not offered in the Spirit
## material choice.
func spirit_materials(p: int) -> Array:
	var out := []
	for u in players[p]["spent"]:
		# A unit that "cannot be Tributed or Sacrificed" (a God in Spent) is never offered.
		if d(u)["cost_kind"] == "ap" and is_unit(u) and not is_extra(u) and current_cost(u) > 0 and not cannot_be_tributed(u):
			out.append(u)
	return out


## Indices of a subset of `values` (non-negative ints) summing exactly to `target`, or [] when
## no such subset exists (also [] for target <= 0). Deterministic: the first subset found by a
## dynamic programme over the values in order.
static func exact_subset(values: Array, target: int) -> Array:
	if target <= 0:
		return []
	# reach[s] = index of the value that first reached sum s (-1: unreachable; s 0 is the seed).
	var reach := []
	reach.resize(target + 1)
	reach.fill(-2)
	reach[0] = -1
	var prev := []
	prev.resize(target + 1)
	prev.fill(-1)
	for i in values.size():
		var v := int(values[i])
		if v <= 0:
			continue
		for s in range(target, v - 1, -1):
			if reach[s] == -2 and reach[s - v] != -2:
				reach[s] = i
				prev[s] = s - v
	if reach[target] == -2:
		return []
	var out := []
	var s2 := target
	while s2 > 0:
		out.push_front(reach[s2])
		s2 = prev[s2]
	return out


## True when some combination of p's Spirit materials totals exactly `need`.
func spirit_payable(p: int, need: int) -> bool:
	return not exact_subset(spirit_materials(p).map(func(u): return current_cost(u)), need).is_empty()


func _op_spirit_materials(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = ans
		return R.CONT
	var need: int = extra_cost(f["src"])
	var opts := []
	for u in spirit_materials(f["ctl"]):
		var o := card_option(u, "%s (cost %d)" % [name_of(u), current_cost(u)])
		o["value"] = current_cost(u)
		opts.append(o)
	# `min_total` is kept as the required total for older readers; `total_exact` makes it exact.
	return ask(f, f["ctl"], "select", "Exhaust units from Spent whose current costs total exactly %d." % need,
		opts, 1, opts.size(), true, {"min_total": need, "total_required": need, "total_exact": true, "reveal_pile": true})


func _op_move_slot(f: Dictionary, op: Dictionary) -> int:
	var uid: int = f["src"] if not op.has("target") else refs(f, op["target"])[0]
	var slot: int = eval_num(f, op["slot"])
	if not unit_on_field(uid) or players[cards[uid]["ctl"]]["units"][slot] != -1:
		return R.CONT
	f["committed"] = true
	var from := fx_pos(uid)
	move_unit_slot(uid, slot)
	if op.get("nimble", false):
		cards[uid]["moved_turn"] = turn
		decrement_status(uid, "nimble")
	add_log("%s moves to %s row, column %d." % [name_of(uid), "front" if slot_row(slot) == 0 else "back", slot_col(slot) + 1])
	# Both seats see the move (the card slides from its old zone; FxCardEffects.move).
	add_fx({"k": "move", "from": from, "at": fx_pos(uid)})
	emit("moved", {"self": uid, "ctl": cards[uid]["ctl"], "player": active})
	emit("own_unit_moved", {"unit": uid, "ctl": cards[uid]["ctl"], "player": active})
	return R.CONT

