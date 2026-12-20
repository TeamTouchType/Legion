class_name BattleOps
extends FusionOps
## Battle rules: who may attack and what, the attack command ops, damage resolution,
## type advantage, Burn, and the read-only battle preview shown to the attacker.


# ---------------------------------------------------------------- combat

## The Great Leviathan (197): "If your opponent Controls a Unit: this Unit can make a second attack." True while unit
## `uid` has attacked once this turn and may attack again.
func _second_attack_ok(uid: int) -> bool:
	return has_flag(uid, "second_attack") and int(cards[uid].get("attacks_n", 1)) < 2 \
			and not field_units(opp(int(cards[uid]["ctl"]))).is_empty()


func _attack_check(p: int, uid: int, mode: String = "") -> String:
	var inst: Dictionary = cards[uid]
	if inst["ctl"] != p or inst["zone"] != "unit": return "Not your unit."
	if phase != PHASE_BATTLE: return "Attacks happen in the Battle Phase."
	if inst["stance"] != "atk": return "Only Attack-stance units can attack."
	if inst["attacked_turn"] == turn and not _second_attack_ok(uid): return "This unit already attacked this turn."
	if status_count(uid, "paralyse") > 0: return "Paralysed."
	var why := _cannot_attack_reason(uid)
	if why != "": return why
	if attack_targets(uid).is_empty(): return "No legal attack target."
	return _attack_mode_check(uid, mode)


func _cannot_attack_reason(uid: int) -> String:
	if attack_stance_locked(uid):
		return "Dragon Rider cannot attack while protected by a Dragon."
	# Zorath (22), Tritu (176): "Adjacent Units cannot declare an Attack" (its controller's own).
	for other in adjacent_units(uid):
		if has_flag(other, "adjacent_no_attack"):
			return "%s prevents adjacent units from attacking." % name_of(other)
	# Owlbear Druid (189): "Your opponent's Units with the same Race as this Unit cannot attack", read continuously
	# from Owlbear's current Race.
	var race := unit_race(uid)
	if race != "":
		for o in field_units(opp(cards[uid]["ctl"])):
			if has_flag(o, "same_race_no_attack") and unit_race(o) == race:
				return "%s prevents %s units from attacking." % [name_of(o), race]
	return ""


## Why unit `uid` may not attack at all while the board stays as it is ("" = it may): the card
## locks above (Zorath, Tritu, Owlbear Druid, Dragon Rider). Phase, stance, Paralyse and targets
## are not part of it. Read-only; the bot's stance scoring uses it to skip attacks that cannot happen.
func attack_locked_reason(uid: int) -> String:
	if not unit_on_field(uid):
		return "Not on the Field."
	return _cannot_attack_reason(uid)


## Legal attack targets: opposing unit uids, plus -1 for a direct attack.
func attack_targets(uid: int) -> Array:
	var p: int = cards[uid]["ctl"]
	var foes := field_units(opp(p))
	var out := []
	for u in foes:
		if not is_protected(u) or status_count(uid, "infiltrate") > 0:
			out.append(u)
	# Demented Apparition: "Your opponent's Units cannot attack other Units if they can attack this Unit." `out` holds
	# exactly the units this attacker can attack, so a protected Apparition still restricts an Infiltrate attacker but
	# not an ordinary one. Only the other Units are removed: a direct attack the attacker may make stays legal.
	var lures := out.filter(func(u): return has_flag(u, "taunt"))
	if not lures.is_empty():
		out = lures
	if foes.is_empty() or has_flag(uid, "direct_attack"):
		out.append(-1)
	return out


## The attack modes `uid` offers as separate actions. A unit that may attack directly (Diggie, Flying Sandworm) while
## there are opposing units it could attack instead gets two: "unit" (pick an opposing unit) and "direct" (no choice).
## Every other unit has one action and returns []. Blind units attack a random legal target, so they never split.
func attack_modes(uid: int) -> Array:
	if status_count(uid, "blind") > 0:
		return []
	var targets := attack_targets(uid)
	if not (-1 in targets) or targets.size() < 2:
		return []
	return ["unit", "direct"]


## Why the attack mode `mode` ("unit" / "direct", "" = no mode) is not legal for `uid` now.
func _attack_mode_check(uid: int, mode: String) -> String:
	if mode == "":
		return ""
	if not (mode in ["unit", "direct"]):
		return "Invalid attack mode."
	if status_count(uid, "blind") > 0:
		return "Blind: this unit attacks a random target."
	var targets := attack_targets(uid)
	if mode == "direct" and not (-1 in targets):
		return "This unit cannot attack directly now."
	if mode == "unit" and targets.filter(func(t): return t != -1).is_empty():
		return "No opposing unit can be attacked."
	return ""


## Attack targets narrowed to the declared mode: "unit" drops the direct attack, "direct"
## keeps only it, "" keeps every legal target.
func _mode_targets(targets: Array, mode: String) -> Array:
	match mode:
		"unit": return targets.filter(func(t): return t != -1)
		"direct": return targets.filter(func(t): return t == -1)
	return targets


func _op_attack_target(f: Dictionary, op: Dictionary) -> int:
	var uid: int = f["src"]
	var targets := attack_targets(uid)
	if status_count(uid, "blind") > 0:
		f["vars"][op["as"]] = targets[rng.randi_range(0, targets.size() - 1)]
		f["vars"]["blind"] = true
		return R.CONT
	targets = _mode_targets(targets, String(op.get("mode", "")))
	if targets.is_empty():
		add_log("%s has no legal attack target." % name_of(uid))
		return R.END
	if targets == [-1]:
		f["vars"][op["as"]] = -1          # "Attack Direct": nothing to choose
		return R.CONT
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = ans[0]
		return R.CONT
	var opts := []
	for t in targets:
		if t == -1:
			opts.append({"v": -1, "label": "Attack %s directly" % pname(opp(f["ctl"]))})
		else:
			opts.append(card_option(t, "Attack " + _target_label(t, f["ctl"])))
		# Preview of the battle from current public state (presentation only).
		opts[-1]["preview"] = battle_preview(uid, t)
	return ask(f, f["ctl"], "attack_target", "Choose a target for %s." % name_of(uid), opts, 1, 1, true)


func _op_attack_declare(f: Dictionary, _op: Dictionary) -> int:
	f["committed"] = true
	var uid: int = f["src"]
	var p: int = f["ctl"]
	var target: int = f["vars"]["target"]
	cards[uid]["attacks_n"] = int(cards[uid].get("attacks_n", 0)) + 1 if cards[uid]["attacked_turn"] == turn else 1
	cards[uid]["attacked_turn"] = turn
	var desc := "%s attacks %s" % [name_of(uid), pname(opp(p)) + " directly" if target == -1 else name_of(target)]
	add_log("%s%s." % [desc, " (Blind: random target)" if f["vars"].get("blind", false) else ""])
	add_fx({"k": "attack", "from": {"p": p, "slot": cards[uid]["slot"]},
		"to": {"p": opp(p), "slot": cards[target]["slot"]} if target != -1 else {"p": opp(p), "direct": true}})
	if f["vars"].get("blind", false):
		decrement_status(uid, "blind")
	if target != -1 and is_protected(target):
		f["vars"]["infiltrated"] = true
		decrement_status(uid, "infiltrate")
		add_log("%s uses Infiltrate (Infiltrate -1)." % name_of(uid))
	f["vars"]["column"] = column_of(target) if target != -1 else column_of(uid)
	return R.CONT


func _op_attack_window(f: Dictionary, _op: Dictionary) -> int:
	var uid: int = f["src"]
	var target: int = f["vars"]["target"]
	# column: the attacked column (the target's, or the attacker's for a direct attack); attacker_column: the
	# attacker's own column (Magic Cylinder, Damage Conversion).
	var ev := {"name": "attack", "player": f["ctl"], "attacker": uid, "target": target, "column": f["vars"]["column"],
		"attacker_column": column_of(uid),
		"lks": {uid: {"atk": atk_of(uid), "def": def_of(uid)}},
		"text": "%s attacks %s" % [name_of(uid), "directly" if target == -1 else name_of(target)]}
	f["event"] = ev
	_splice(f, [{"op": "window", "event": ev}])
	return R.CONT


## The public "battle" presentation event, written when a declared attack actually resolves (after its Trap window,
## past every "does not resolve" check). Clients play the strike here, never at the declaration, so an attack a Trap
## stops never lunges. Same shape as the "attack" event, with the combatants' positions now. It goes first in log
## entry `entry` (the first entry the battle writes), ahead of the battle's damage and destructions.
func _battle_fx(a: int, target: int, entry: int) -> void:
	var p: int = cards[a]["ctl"]
	var fx := {"k": "battle", "from": {"p": p, "slot": cards[a]["slot"]},
		"to": {"p": cards[target]["ctl"], "slot": cards[target]["slot"]} if target != -1 else {"p": opp(p), "direct": true}}
	if entry >= log_entries.size():
		add_log(" ")   # nothing was written (a 0-damage hit): a fresh public entry the clients have not seen
	if String(log_entries[entry]["pub"]) == "":
		add_fx(fx)
		return
	log_entries[entry]["fx"].insert(0, fx)


## Type advantage bonus: 6, plus 6 for each active Elemental Mastery ("Your Type Advantage gains +6 ATK / DEF").
func type_bonus(p: int) -> int:
	return 6 + 6 * count_flag(p, "elemental_mastery")


## Burn resolves after a completed (not cancelled/negated) attack, win or lose. The count is captured before battle so
## destruction resets cannot hide it.
func _apply_burn(a: int, p: int, burn: int) -> void:
	if burn <= 0 or winner != -1:
		return
	if unit_on_field(a):
		status_fx(a, "status_tick", "burn", burn)
		decrement_status(a, "burn", status_count(a, "burn"))   # with its "status_expire"
	change_hp(p, -burn, " (Burn on %s after its attack)" % name_of(a))


## Which of two Types has the advantage: 1 the first, -1 the second, 0 neither (a Unit with no Type never has it).
static func advantage(type_a: String, type_b: String) -> int:
	if type_a != "" and CardDB.TYPE_ADVANTAGE.get(type_a, "") == type_b:
		return 1
	if type_b != "" and CardDB.TYPE_ADVANTAGE.get(type_b, "") == type_a:
		return -1
	return 0


## What a battle does by its numbers alone, before anything saves a unit: {"outcome" ("win", "trade", "stalemate" or
## "loss", for the attacker), "a_dies", "t_dies", "dmg_opp", "dmg_you"} (the Damage the defender's and the attacker's
## controllers take; Burn is apart). `av`, `dv`: the values of battle_values; `def_atk`: the defender is in Attack
## stance; `pierce`: the attacker has Pierce; `no_dmg`: its attacks do not inflict damage.
static func battle_result(av: int, dv: int, def_atk: bool, pierce: bool, no_dmg: bool) -> Dictionary:
	if av > dv:
		return {"outcome": "win", "a_dies": false, "t_dies": true, "dmg_opp": av - dv if (def_atk or pierce) and not no_dmg else 0, "dmg_you": 0}
	if av == dv:
		return {"outcome": "trade" if def_atk else "stalemate", "a_dies": def_atk, "t_dies": def_atk, "dmg_opp": 0, "dmg_you": 0}
	return {"outcome": "loss", "a_dies": def_atk, "t_dies": false, "dmg_opp": 0, "dmg_you": dv - av}


## The values a battle compares (shared by the battle itself and its preview): attacker ATK
## and defender ATK or DEF by stance, with the type-advantage bonus on the advantaged side.
func battle_values(a: int, target: int) -> Dictionary:
	var p: int = cards[a]["ctl"]
	var q: int = cards[target]["ctl"]
	var av := atk_of(a)
	var defending_atk: bool = cards[target]["stance"] == "atk"
	var dv := atk_of(target) if defending_atk else def_of(target)
	var notes := []
	var adv := ""
	var bonus := 0
	match advantage(unit_type(a), unit_type(target)):
		1:
			bonus = type_bonus(p)
			av += bonus
			adv = "attacker"
			notes.append("type advantage +%d to attacker" % bonus)
		-1:
			bonus = type_bonus(q)
			dv += bonus
			adv = "defender"
			notes.append("type advantage +%d to defender" % bonus)
	return {"av": av, "dv": dv, "defending_atk": defending_atk, "notes": notes, "adv": adv, "bonus": bonus}


## Why battle destruction of `uid` by an opponent with `vs` ({"atk", "type"}) would be
## prevented right now ("" = it would not). Mirrors destroy() for previews.
func _battle_survives(uid: int, vs: Dictionary) -> String:
	if has_flag(uid, "battle_immune_high_atk") and vs["atk"] >= CardScripts.HIGH_ATK_IMMUNE:
		return "%s cannot be destroyed by a unit with %d+ ATK" % [name_of(uid), CardScripts.HIGH_ATK_IMMUNE]
	if has_flag(uid, "battle_immune_earth") and vs["type"] == "Earth":
		return "%s cannot be destroyed by an Earth unit" % name_of(uid)   # Parasitic Carnivore Plant
	if unit_race(uid) == "Warrior":
		for g in field_units(cards[uid]["ctl"]):
			if g != uid and has_flag(g, "warrior_guard") and column_of(g) == column_of(uid):
				# The guard's Shield only saves a unit that can receive it.
				if status_count(uid, "curse") == 0:
					return "%s is protected by %s" % [name_of(uid), name_of(g)]
	if status_count(uid, "eternal") > 0:
		return "Shield saves %s" % name_of(uid)
	if upgrade_ready(uid, CardUpgrades.MAGIC_SHIELD):
		return "Magic Shield saves %s" % name_of(uid)
	return ""


## Preview of attacking `target` (-1 = direct) with `a`, from the current public state only. Unknown set Spells/Traps
## and triggered effects can still change the result, so `hidden_risk` flags opposing set cards. Never mutates state.
func battle_preview(a: int, target: int) -> Dictionary:
	var p: int = cards[a]["ctl"]
	var q := opp(p)
	var no_dmg := has_flag(a, "no_battle_damage")
	var burn := status_count(a, "burn")
	var hidden := false
	for u in players[q]["backrow"]:
		if u != -1 and not is_face_up(u):
			hidden = true
	var pv := {"target": target, "hidden_risk": hidden, "burn": burn, "notes": [], "atk_base": atk_of(a)}
	if target == -1:
		pv["outcome"] = "direct"
		pv["av"] = atk_of(a)
		pv["dmg_opp"] = 0 if no_dmg else atk_of(a)
		pv["dmg_you"] = burn
		pv["a_dies"] = false
		pv["t_dies"] = false
		pv["verdict"] = "neutral" if no_dmg else "good"
		if no_dmg:
			pv["notes"].append("%s attacks do not inflict damage" % possessive(name_of(a)))
		if burn > 0:
			pv["notes"].append("Burn: you take %d Damage after the attack" % burn)
		return pv
	var calc := battle_values(a, target)
	var av: int = calc["av"]
	var dv: int = calc["dv"]
	var def_atk: bool = calc["defending_atk"]
	pv["av"] = av
	pv["dv"] = dv
	pv["defending_atk"] = def_atk
	pv["adv"] = calc["adv"]
	pv["bonus"] = calc["bonus"]
	pv["def_base"] = atk_of(target) if def_atk else def_of(target)
	var a_vs := {"atk": atk_of(a), "type": unit_type(a)}
	var t_vs := {"atk": atk_of(target), "type": unit_type(target)}
	var r := battle_result(av, dv, def_atk, status_count(a, "pierce") > 0, no_dmg)
	var a_dies: bool = r["a_dies"]
	var t_dies: bool = r["t_dies"]
	var dmg_opp: int = r["dmg_opp"]
	var dmg_you: int = r["dmg_you"]
	if r["outcome"] == "win":
		if def_atk and no_dmg:
			pv["notes"].append("%s attacks do not inflict damage" % possessive(name_of(a)))
		elif not def_atk and dmg_opp > 0:
			pv["notes"].append("Pierce: %d excess damage" % dmg_opp)
	if t_dies:
		var why := _battle_survives(target, a_vs)
		if why != "":
			t_dies = false
			pv["notes"].append(why)
	if a_dies:
		var why2 := _battle_survives(a, t_vs)
		if why2 != "":
			a_dies = false
			pv["notes"].append(why2)
	dmg_you += burn
	if burn > 0:
		pv["notes"].append("Burn: you take %d Damage after the attack" % burn)
	var verdict := "neutral"
	if (t_dies and not a_dies) or (not t_dies and not a_dies and dmg_opp > 0 and dmg_you == 0):
		verdict = "good"
	elif (a_dies and not t_dies) or (not t_dies and not a_dies and dmg_you > 0 and dmg_opp == 0):
		verdict = "bad"
	pv["outcome"] = r["outcome"]
	pv["a_dies"] = a_dies
	pv["t_dies"] = t_dies
	pv["dmg_opp"] = dmg_opp
	pv["dmg_you"] = dmg_you
	pv["verdict"] = verdict
	return pv


## The public presentation event of a declared attack that does not resolve (its attacker or target is gone, or the
## target is now Protected): {"k": "miss", "p": the attacking player, "at": the attacker's board position, or {} when
## it has left the Field}. The attack fizzles too ("fizzle", why "attack"), on the attacker, or on the attacked unit
## when the attacker has gone; it carries the sound cue (the miss is silent).
func _miss_fx(a: int, p: int, t: int = -1) -> void:
	add_fx({"k": "miss", "p": p, "at": fx_pos(a) if cards.has(a) and cards[a]["zone"] == "unit" else {}})
	var on := a if unit_on_field(a) else (t if t != -1 and unit_on_field(t) else -1)
	fizzle_fx(on, "attack", p)


func _op_battle(f: Dictionary, _op: Dictionary) -> int:
	var a: int = f["src"]
	var target: int = f["vars"]["target"]
	var p: int = f["ctl"]
	var q := opp(p)
	if not unit_on_field(a) or cards[a]["ctl"] != p or cards[a]["stance"] != "atk":
		add_log("The attack does not resolve (attacker no longer able to attack).")
		_miss_fx(a, p, target)
		return R.END
	if target == -1:
		if not (-1 in attack_targets(a)):
			add_log("The direct attack is no longer legal.")
			_miss_fx(a, p, target)
			return R.END
		var dburn := status_count(a, "burn")
		var dmg := atk_of(a)
		var entry := log_entries.size()
		if has_flag(a, "no_battle_damage"):
			add_log("%s attacks do not inflict damage." % possessive(name_of(a)))
		else:
			change_hp(q, -dmg, " (direct attack by %s)" % name_of(a))
		_battle_fx(a, -1, entry)
		_apply_burn(a, p, dburn)
		return R.CONT
	if not unit_on_field(target) or cards[target]["ctl"] != q:
		add_log("The attack does not resolve (target left the Field).")
		_miss_fx(a, p, target)
		return R.END
	if is_protected(target) and not f["vars"].get("infiltrated", false):
		add_log("The attack does not resolve (target is now protected).")
		_miss_fx(a, p, target)
		return R.END
	# Snapshot both combatants first: destruction is simultaneous for immunity checks.
	var snap_a := {"atk": atk_of(a), "type": unit_type(a), "debilitated": is_debilitated(a)}
	var burn_before := status_count(a, "burn")
	var pierce_before := status_count(a, "pierce")
	var snap_t := {"atk": atk_of(target), "type": unit_type(target), "debilitated": is_debilitated(target)}
	var calc := battle_values(a, target)
	var av: int = calc["av"]
	var dv: int = calc["dv"]
	var defending_atk: bool = calc["defending_atk"]
	var notes: Array = calc["notes"]
	# The units this battle would destroy; a Man's Best Friend's controller chooses first whether to use it (the
	# defender's, then the attacker's), and the op then runs again from the top, nothing done yet.
	var no_dmg := has_flag(a, "no_battle_damage")
	var r := battle_result(av, dv, defending_atk, pierce_before > 0, no_dmg)
	var doomed := []
	var doomed_vs := {}
	if r["t_dies"]:
		doomed.append(target)
		doomed_vs[target] = snap_a
	if r["a_dies"]:
		doomed.append(a)
		doomed_vs[a] = snap_t
	if ask_guards(f, doomed, "battle", doomed_vs) == R.WAIT:
		return R.WAIT
	var guards := take_guards(f)
	var g_t := int(guards.get(target, -1))
	var g_a := int(guards.get(a, -1))
	var summary := "%s %d vs %s %s %d" % [name_of(a), av, name_of(target), "ATK" if defending_atk else "DEF", dv]
	if notes:
		summary += " (" + ", ".join(notes) + ")"
	add_log("Battle: " + summary + ".")
	_battle_fx(a, target, log_entries.size() - 1)
	# `dmg`: the Damage the defender's controller takes from this battle when the attacker destroys its target
	# (carried by the "destroyed_opp_unit" event, Reaper Crab 233).
	if int(r["dmg_opp"]) > 0:
		snap_a["dmg"] = int(r["dmg_opp"])
	if defending_atk:
		if av > dv:
			destroy(target, "battle", a, p, snap_a, g_t)
			if winner == -1:
				if no_dmg:
					add_log("%s attacks do not inflict damage." % possessive(name_of(a)))
				else:
					change_hp(q, -(av - dv), " (battle)")
		elif av == dv:
			destroy(target, "battle", a, p, snap_a, g_t)
			destroy(a, "battle", target, q, snap_t, g_a)
		else:
			destroy(a, "battle", target, q, snap_t, g_a)
			if winner == -1:
				change_hp(p, -(dv - av), " (battle)")
	else:
		if av > dv:
			destroy(target, "battle", a, p, snap_a, g_t)
			# Pierce is consumed only when excess damage is actually applied to HP.
			if pierce_before > 0 and winner == -1:
				if no_dmg:
					add_log("%s attacks do not inflict damage (Pierce not used)." % possessive(name_of(a)))
				else:
					if unit_on_field(a):
						decrement_status(a, "pierce")
					change_hp(q, -(av - dv), " (Pierce)")
		elif av < dv:
			change_hp(p, -(dv - av), " (battle)")
	# "If this Unit's Attack does not Destroy the Attacked Unit" (Muscle of the Marked Claw): the battle was fought
	# and the attacked unit is still on the Field (lost, tied without destruction, or saved by a Shield / a guard).
	# Only while the attacker is still on the Field to gain from it.
	if unit_on_field(target) and unit_on_field(a):
		emit("attack_not_destroyed", {"self": a, "target": target, "ctl": p, "player": active})
	_apply_burn(a, p, burn_before)
	return R.CONT
