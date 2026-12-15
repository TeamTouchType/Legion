class_name FusionOps
extends SpecialOps
## Fusion summoning: which Fusion units can be summoned from the current board, material
## selection against each recipe requirement, and the tribute of the chosen materials.


func _fusion_pool(p: int, sources: Array) -> Array:
	var pool := []
	# Owner, 8 Dec 2026: a Debilitated unit can be Tributed (Debilitate stops only sacrifice and effects).
	if "field" in sources:
		pool += field_units(p)
	# 2026-11-17 (Tag Team - S): "colN" = the units in column N (resolved from "column" by _fusion_sources).
	for src in sources:
		if String(src).begins_with("col") and String(src) != "column":
			var col := int(String(src).substr(3))
			pool += field_units(p).filter(func(u): return column_of(u) == col)
	if "spent" in sources:
		pool += players[p]["spent"].filter(func(u): return is_unit(u))
	if player_has_flag(p, "hand_fusion"):
		pool += players[p]["hand"].filter(func(u): return is_unit(u))
	# 2026-11-18: a unit that "cannot be Tributed or Sacrificed" is never a material, from any source.
	return pool.filter(func(u): return not cannot_be_tributed(u))



func _mat_stats(u: int) -> Dictionary:
	if unit_on_field(u):
		return {"atk": atk_of(u), "def": def_of(u), "type": unit_type(u), "race": unit_race(u)}
	return {"atk": base_atk(u), "def": base_def(u), "type": unit_type(u), "race": unit_race(u)}


func _req_ok(u: int, req: Dictionary, chosen: Array) -> bool:
	var s := _mat_stats(u)
	# Elemental (owner's CSV, 11 Dec 2026): "First time this Unit is used for a Fusion, it counts as any Type."
	var any_type := upgrade_ready(u, CardUpgrades.ELEMENTAL)
	for k in req:
		var v = req[k]
		if any_type and k in ["type", "type_in", "has_type"] and (k != "has_type" or v):
			continue
		match k:
			"race": if s["race"] != v: return false
			"type": if s["type"] != v: return false
			"category": if not (category(u) in v): return false
			"atk_min": if s["atk"] < v: return false
			"def_min": if s["def"] < v: return false
			# 2026-11-03 "Unit with 20 or more ATK or DEF": either current stat reaches v.
			"stat_min": if s["atk"] < v and s["def"] < v: return false
			"has_buff": if has_any_buff(u) != v: return false
			"has_debuff": if has_any_debuff(u) != v: return false
			"has_type": if (s["type"] != "") != v: return false
			"same_type_as":
				if chosen.size() <= v:
					return false
				var other: int = chosen[v]
				var other_any := upgrade_ready(other, CardUpgrades.ELEMENTAL)
				var ot := String(_mat_stats(other)["type"])
				if not (any_type and (other_any or ot != "")) and not (other_any and s["type"] != "") \
						and (s["type"] == "" or s["type"] != ot):
					return false
			# 2026-11-24 (Bahatia): "a Unit that is either Dark, Light or Physical".
			"type_in": if not (s["type"] in v): return false
	return true


## True when `chosen` can be completed into a distinct assignment of `reqs` from `pool`.
## `need_field`: the assignment must use at least one Field material, because only a Field
## material leaving frees a zone for the Fusion unit (P-16, F03-08).
func _assignable(reqs: Array, pool: Array, chosen: Array, need_field: bool = false) -> bool:
	var i := chosen.size()
	if i >= reqs.size():
		if not need_field:
			return true
		for c in chosen:
			if unit_on_field(c):
				return true
		return false
	for u in pool:
		if u in chosen:
			continue
		if _req_ok(u, reqs[i], chosen):
			if _assignable(reqs, pool, chosen + [u], need_field):
				return true
	return false


## True when p has no free unit zone, so a Fusion summon needs a Field material to free one.
## A method unit that leaves the Field before the summon (`exclude` with `exclude_frees`) frees its own
## zone; one that leaves only after it (Seppuku since 2026-11-03) does not. `leaver` (Void Basilisk,
## owner 3 Dec 2026 FB-9) leaves the Field before the summon either way (as its cost, or as one of the
## materials), so its zone counts as free while it may still be a material.
func _fusion_needs_field_mat(p: int, exclude: int = -1, exclude_frees: bool = true, leaver: int = -1) -> bool:
	if not free_unit_slots(p).is_empty():
		return false
	if leaver != -1 and unit_on_field(leaver) and cards[leaver]["ctl"] == p:
		return false
	return not (exclude_frees and exclude != -1 and unit_on_field(exclude) and cards[exclude]["ctl"] == p)


## Fusion materials player p could use among `sources`, optionally excluding one uid.
## Owner rule 2026-10-18: no Fusion, Arcane or Spirit summon happens in the Battle Phase (either
## player's), whatever card offers it.
const NO_EXTRA_IN_BATTLE := "Fusion, Arcane and Spirit summons cannot be made in the Battle Phase."


## True while Extra Deck summons are not allowed (the Battle Phase).
func extra_summons_locked() -> bool:
	return phase == PHASE_BATTLE


## Fusion units player p could summon now from `sources`; none in the Battle Phase. `exclude` is never
## a material; `exclude_frees`: it leaves the Field before the summon, freeing its zone. `leaver`: a
## method unit that may be a material and leaves the Field either way (see _fusion_needs_field_mat).
## 2026-12-09 batch 4: none while a Domain Tesseract - Race, Monster line stops Tributes ("Both players cannot Tribute Units").
func fusion_candidates(p: int, sources: Array, exclude: int = -1, exclude_frees: bool = true, leaver: int = -1) -> Array:
	if extra_summons_locked() or domain_lock_reason(p, "tribute") != "":
		return []
	var pool := _fusion_pool(p, sources).filter(func(u): return u != exclude)
	var need_field := _fusion_needs_field_mat(p, exclude, exclude_frees, leaver)
	var out := []
	for u in players[p]["extra"]:
		if category(u) != "fusion" or _summon_blocked(p, unit_type(u)):
			continue
		var reqs: Array = script_of(u).get("fusion", [])
		if reqs.is_empty():
			continue
		if _assignable(reqs, pool, [], need_field):
			out.append(u)
	return out


## Ends the effect quietly when no Fusion Summon from `sources` is possible right now, so an
## optional "You can Fusion Summon" (Tag Team - S, Bronze Salaman) is never offered for nothing.
func _op_fusion_possible(f: Dictionary, op: Dictionary) -> int:
	return R.CONT if not fusion_candidates(f["ctl"], _fusion_sources(f, op["sources"])).is_empty() else R.END


## 2026-11-17: the op's sources with "column" resolved to the frame card's column ("colN").
func _fusion_sources(f: Dictionary, sources: Array) -> Array:
	var out := []
	for src in sources:
		if String(src) == "column":
			if cards.has(f["src"]) and unit_on_field(f["src"]):
				out.append("col%d" % column_of(f["src"]))
		else:
			out.append(src)
	return out


## F04-22 / F07 (2026-10-17): every Fusion method makes all of its choices first, while its
## source is still where it was: the Fusion unit, each material (picked on the board for Field
## materials), the zone and the stance. The Attack/Defense stance choice is the final, committing
## step (F07 removed the separate Confirm). Until then everything is cancellable and nothing has
## changed (only frame vars are written). Costs, self-destruction / exhaustion, the response
## window and the summon follow; `_op_fusion` rechecks the plan before anything is tributed.
## Op fields: sources, exclude_self (the method unit is never a material), frees_zone (it leaves the
## Field before the summon, so its zone is free for the Fusion unit; defaults to exclude_self),
## self_material (FB-9, Void Basilisk: the method unit may be a material and leaves the Field either
## way, so its zone counts as free), cancellable.
func _op_fusion_pick(f: Dictionary, op: Dictionary) -> int:
	var cancellable: bool = op.get("cancellable", true)
	var frees: bool = op.get("frees_zone", op.get("exclude_self", false))
	var ans: Variant = take_answer(f)
	if ans != null:
		_fusion_plan_ops(f, int(ans[0]), op["sources"], frees, cancellable)
		return R.CONT
	f["vars"].erase("fusion_ready")
	if op.get("exclude_self", false):
		f["vars"]["fusion_exclude"] = f["src"]     # the method unit is never its own material
		f["vars"]["fusion_exclude_frees"] = frees
	elif op.get("self_material", false):
		f["vars"]["fusion_leaver"] = f["src"]      # FB-9: it may be its own material
	var cands := fusion_candidates(f["ctl"], op["sources"], f["vars"].get("fusion_exclude", -1), f["vars"].get("fusion_exclude_frees", true),
		f["vars"].get("fusion_leaver", -1))
	if cands.is_empty():
		add_log(NO_EXTRA_IN_BATTLE if extra_summons_locked() else "No Fusion Summon is possible.")
		return R.END
	var opts := []
	for u in cands:
		opts.append(card_option(u))
	return ask(f, f["ctl"], "select", "Choose a Fusion unit to summon.", opts, 1, 1, cancellable, {"reveal_pile": true})


## Splices the material, zone and stance choices for Fusion unit `fu`.
func _fusion_plan_ops(f: Dictionary, fu: int, sources: Array, leaves: bool, cancellable: bool) -> void:
	f["vars"]["fusion"] = fu
	f["vars"]["fmats"] = []
	f["vars"]["fsources"] = sources
	var ops := []
	for i in script_of(fu)["fusion"].size():
		ops.append({"op": "fusion_mat", "i": i, "cancellable": cancellable})
	# Zones the Field materials (and a paying unit that leaves) will free count (P-16).
	ops.append({"op": "pick_slot", "zone": "unit", "as": "fslot", "freeing": "$fmats", "free_src": leaves, "for": fu, "cancellable": cancellable})
	# Owner, 10 Dec 2026: an Extra Deck summon in the prompt window always offers Attack or Defense (`ask`).
	ops.append({"op": "pick_stance", "as": "stance", "for": fu, "cancellable": cancellable, "ask": true})
	ops.append({"op": "fusion_ready"})
	_splice(f, ops)


## F07: the stance answer completes the plan; no further Confirm prompt is asked.
func _op_fusion_ready(f: Dictionary, op: Dictionary) -> int:
	f["vars"]["fusion_ready"] = true
	return R.CONT


## True while the confirmed plan (Fusion unit, materials in requirement order) is still legal:
## rechecked after the cost, the response window and any triggers (P-15 / P-16).
func _fusion_plan_valid(f: Dictionary) -> bool:
	var p: int = f["ctl"]
	var fu: int = f["vars"].get("fusion", -1)
	if not (fu in players[p]["extra"]) or _summon_blocked(p, unit_type(fu)):
		return false
	var reqs: Array = script_of(fu).get("fusion", [])
	var mats: Array = f["vars"].get("fmats", [])
	if mats.size() != reqs.size():
		return false
	var ex: int = f["vars"].get("fusion_exclude", -1)
	var pool := _fusion_pool(p, f["vars"]["fsources"]).filter(func(u): return u != ex)
	var chosen := []
	for i in mats.size():
		var m: int = mats[i]
		if not (m in pool) or m in chosen or not _req_ok(m, reqs[i], chosen):
			return false
		chosen.append(m)
	if free_unit_slots(p).is_empty():
		for m in mats:
			if unit_on_field(m):
				return true
		return false
	return true


## Skips the rest of a failed effect; a used Spell/Trap still finishes.
func _fusion_fizzle(f: Dictionary) -> int:
	for j in range(f["pc"] + 1, f["ops"].size()):
		if f["ops"][j]["op"] == "finish_card":
			f["pc"] = j
			return R.STAY
	return R.END


## The Fusion summon itself. With a completed plan it tributes and places; without one (a
## triggered method such as Tag Team - S) it first runs the same choice steps.
## Op fields: sources; not_self (the method unit is never a material); then (ops run right after the
## Fusion unit lands, before its On Summon effects, and only when it does: "..., then Exhaust this
## Unit", Void Basilisk and Seppuku, 2026-11-03).
func _op_fusion(f: Dictionary, op: Dictionary) -> int:
	var p: int = f["ctl"]
	if not f["vars"].get("fusion_ready", false):
		if op.get("planned", false):
			return R.CONT                 # the plan was abandoned (no candidates / materials)
		var planned: Dictionary = op.duplicate()
		planned["planned"] = true
		_splice(f, [{"op": "fusion_pick", "sources": _fusion_sources(f, op["sources"]), "cancellable": not f["committed"],
			"exclude_self": op.get("not_self", false), "frees_zone": false}, planned])
		return R.CONT
	f["vars"].erase("fusion_ready")
	var fu: int = f["vars"]["fusion"]
	if not _fusion_plan_valid(f):
		# 2026-12-02: the Fusion unit is still in the Extra Deck, unseen by the opponent: named to its owner only.
		add_log("The chosen Fusion materials are no longer available, so the Fusion Summon fails.",
			{p: "The chosen Fusion materials are no longer available, so the Fusion Summon of %s fails." % name_of(fu)})
		fizzle_fx(int(f["src"]) if is_public_card(int(f["src"])) else -1, "fusion", p)   # owner, 14 Dec 2026 (#23)
		return _fusion_fizzle(f)
	var ops := [{"op": "fusion_tribute"}, {"op": "place", "target": fu, "slot": "$fslot", "stance": "$stance"}, {"op": "tribute_bonus", "target": fu}]
	ops += op.get("then", [])
	ops += summon_tail(fu, p)
	_splice(f, ops)
	return R.CONT


func _op_fusion_mat(f: Dictionary, op: Dictionary) -> int:
	var fu: int = f["vars"]["fusion"]
	var reqs: Array = script_of(fu)["fusion"]
	var chosen: Array = f["vars"]["fmats"]
	var ans: Variant = take_answer(f)
	if ans != null:
		chosen.append(ans[0])
		return R.CONT
	var ex: int = f["vars"].get("fusion_exclude", -1)
	var pool := _fusion_pool(f["ctl"], f["vars"]["fsources"]).filter(func(u): return u != ex)
	var need_field := _fusion_needs_field_mat(f["ctl"], ex, f["vars"].get("fusion_exclude_frees", true), f["vars"].get("fusion_leaver", -1))
	var ok := []
	for u in pool:
		if u in chosen or not _req_ok(u, reqs[op["i"]], chosen):
			continue
		if _assignable(reqs, pool, chosen + [u], need_field):
			ok.append(u)
	if ok.is_empty():
		add_log("Fusion materials are no longer available.")
		return R.END
	# F04-22 / 2026-10-15: each material is picked by the player, even a sole legal one.
	var opts := []
	for u in ok:
		opts.append(card_option(u, "%s (%s)" % [name_of(u), cards[u]["zone"].capitalize()]))
	return ask(f, f["ctl"], "select", "Choose %s for the summon of %s (material %d of %d)." % [_a_an(_req_text(reqs[op["i"]])), name_of(fu), op["i"] + 1, reqs.size()],
		opts, 1, 1, op.get("cancellable", false), {"reveal_pile": true, "placing": fu})   # arrow from the Fusion unit (2026-10-18)


## "a Fire unit" / "an Earth unit" (fusion material prompts).
static func _a_an(t: String) -> String:
	if t == "":
		return "a material"
	# "unit" sounds like "you-nit": "a unit with 20 or more ATK or DEF", not "an unit".
	if t.to_lower().begins_with("unit"):
		return "a " + t
	return ("an " if "AEIOUaeiou".contains(t.substr(0, 1)) else "a ") + t


## Material requirement as a noun phrase: "Fire Mage", "Basic Unit", "unit with at least 20 ATK".
func _req_text(req: Dictionary) -> String:
	var adj := []
	var noun := "unit"
	var tail := []
	for k in req:
		var v = req[k]
		match k:
			"type": adj.append(String(v))
			"race": noun = String(v)
			"category": noun = "Basic Unit" if "basic_unit" in v else "unit"
			"atk_min": tail.append("with at least %d ATK" % int(v))
			"def_min": tail.append("with at least %d DEF" % int(v))
			"stat_min": tail.append("with %d or more ATK or DEF" % int(v))
			"has_buff": adj.append("buffed" if v else "unbuffed")
			"has_debuff": adj.append("debuffed" if v else "undebuffed")
			"has_type": tail.append("with a Type" if v else "with no Type")
			"same_type_as": tail.append("of the same Type")
			"type_in": adj.append(" or ".join(v))
	if noun == "Basic Unit" and req.has("race"):
		noun = "Basic " + String(req["race"])
	return " ".join(adj + [noun] + tail)


func _op_fusion_tribute(f: Dictionary, op: Dictionary) -> int:
	var fu: int = f["vars"]["fusion"]
	var mats := []
	for m in f["vars"]["fmats"]:
		mats.append(_mat_stats(m))
		# Elemental: used for this Fusion (counted as any Type), so it is spent, whether or not its Type was needed.
		if upgrade_ready(m, CardUpgrades.ELEMENTAL):
			upgrade_fire(m, CardUpgrades.ELEMENTAL, int(f["ctl"]), is_public_card(m))
	cards[fu]["fusion_mats"] = mats
	_splice(f, [{"op": "tribute", "target": f["vars"]["fmats"].duplicate()}])
	return R.CONT
