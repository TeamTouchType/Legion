class_name BotForecast
extends RefCounted
## A light, public-information battle model the bot uses to look past the move it is scoring. From a snapshot of the
## units on the Field it plays out, greedily:
##
##   1. the rest of the side to move's Battle Phase ("now": its Attack-stance units that have not
##      attacked yet; skipped on the first turn of the game and after the Battle Phase),
##   2. the other side's reply on its next turn ("next": every unit that will be able to attack,
##      since stance changes are free in the Setup Phase, plus the virtual units standing for what
##      it will summon when it has a free zone),
##   3. the first side's follow-up turn (scored, not applied).
##
## Each attack is chosen by its value to the attacker: the worth of a destroyed unit (plus part of
## the unit it was protecting), minus the attacker's worth if it dies, plus the HP swing; a killing
## blow is worth `lethal`. A battle's result and the type advantage are the engine's own
## (BattleOps.battle_result, BattleOps.advantage); who may attack what and what saves a unit follow
## BattleOps, and bot_forecast_engine_test.gd holds the two together. It reads only the Field, which
## both players see, and never changes the match. Weights: BotWeights.

## The flags that can stop a unit on the Field from attacking (BattleOps._cannot_attack_reason).
const LOCK_FLAGS := ["adjacent_no_attack", "same_race_no_attack", "rider_no_attack"]

var w: BotWeights


func _init(weights: BotWeights) -> void:
	w = weights


## Rough worth of a unit on the Field: presence, stats, statuses, Runes and having an effect.
func worth(m: MatchEngine, u: int) -> float:
	return _worth_at(m, u, m.stats_of(u))


func _worth_at(m: MatchEngine, u: int, stats: Vector2i) -> float:
	var v := w.w_unit + w.w_atk * float(stats.x) + w.w_def * float(stats.y)
	var st: Dictionary = m.cards[u]["st"]
	for s in st:
		var n := minf(float(st[s]), w.status_cap)
		v += (w.w_status if CardDB.is_buff(String(s)) else -w.w_status) * n
	v += w.w_rune * float(m.cards[u]["runes"])
	if not m.is_debilitated(u):
		var sc := m.script_of(u)
		if sc.has("abilities") or sc.has("aura") or sc.has("on") or sc.has("flags"):
			v += w.w_effect
	return maxf(v, 1.0)


## Snapshot of the Field for the model: {"units": [records], "hp": [hp0, hp1], "bonus": [type
## bonus per side], "free": [free unit zones per side], "turn", "active"}. BotBrain
## may add "next": {side: next_summon}, what that side will summon instead of an ordinary unit.
func snapshot(m: MatchEngine) -> Dictionary:
	var units := []
	# The flags of each unit, read once; the attack locks are asked for only while some unit on the Field has one.
	var flags := {}
	var locks := false
	for p in 2:
		for u in m.field_units(p):
			var fl: Array = [] if m.is_debilitated(u) else m.script_of(u).get("flags", [])
			flags[u] = fl
			for f in LOCK_FLAGS:
				locks = locks or fl.has(f)
	for p in 2:
		for u in m.field_units(p):
			units.append(_record(m, u, flags[u], locks))
	return {"units": units, "hp": [int(m.players[0]["hp"]), int(m.players[1]["hp"])],
		"bonus": [m.type_bonus(0), m.type_bonus(1)],
		"free": [m.free_unit_slots(0).size(), m.free_unit_slots(1).size()],
		"turn": m.turn, "active": m.active}


## `fl`: the active flags of `u`; `locks`: some unit on the Field has an attack lock (LOCK_FLAGS).
func _record(m: MatchEngine, u: int, fl: Array, locks: bool) -> Dictionary:
	var inst: Dictionary = m.cards[u]
	var slot: int = int(inst["slot"])
	var stats := m.stats_of(u)
	var guarded := false
	if m.unit_race(u) == "Warrior" and m.status_count(u, "curse") == 0:
		for g in m.field_units(int(inst["ctl"])):
			if g != u and m.has_flag(g, "warrior_guard") and m.column_of(g) == m.column_of(u):
				guarded = true
	return {
		"u": u, "p": int(inst["ctl"]), "slot": slot, "col": GameCore.slot_col(slot), "row": GameCore.slot_row(slot),
		"atk": stats.x, "def": stats.y, "stance": String(inst["stance"]), "type": m.unit_type(u),
		# An unused Magic Shield upgrade saves it once, as 1 Shield would.
		"eternal": m.status_count(u, "eternal") + (1 if m.upgrade_ready(u, CardUpgrades.MAGIC_SHIELD) else 0), "para": m.status_count(u, "paralyse"),
		"locked": locks and m.attack_locked_reason(u) != "",
		"attacked": int(inst["attacked_turn"]) == m.turn,
		"imm30": fl.has("battle_immune_high_atk"), "imm_earth": fl.has("battle_immune_earth"),
		"guarded": guarded, "taunt": fl.has("taunt"), "infil": m.status_count(u, "infiltrate") > 0,
		"direct": fl.has("direct_attack"), "nodmg": fl.has("no_battle_damage"),
		"pierce": m.status_count(u, "pierce") > 0, "burn": m.status_count(u, "burn"),
		"blind": m.status_count(u, "blind") > 0, "no_def": fl.has("no_defense"),
		"worth": _worth_at(m, u, stats), "alive": true, "virtual": false,
	}


## The ordinary unit side `p` is expected to summon.
func virtual_unit(p: int) -> Dictionary:
	return {"u": -1, "p": p, "slot": -1, "col": -1, "row": 0, "atk": w.virtual_atk, "def": w.virtual_def, "stance": "atk",
		"type": "", "eternal": 0, "para": 0, "locked": false, "attacked": false, "imm30": false, "imm_earth": false,
		"guarded": false, "taunt": false, "infil": false, "direct": false, "nodmg": false, "pierce": false,
		"burn": 0, "blind": false, "no_def": false, "worth": w.virtual_worth, "alive": true, "virtual": true}


## The unit side `p` can summon next turn with the cards it will hold then (what stays in its Hand and the top of its
## Draw): the one with the highest ATK it can pay for, or {}. Only the Expert bot may ask.
func next_summon(m: MatchEngine, p: int) -> Dictionary:
	var pl: Dictionary = m.players[p]
	var ap := GameCore.BASE_AP
	for e in pl["ap_next"]:
		ap += int(e["n"])
	var draw: Array = pl["draw"]
	var best := -1
	for u in pl["hand"] + draw.slice(maxi(0, draw.size() - GameCore.BASE_DRAW)):
		if m.is_unit(u) and m.d(u).get("atk", null) != null and m.current_cost(u) in range(ap + 1) \
				and (best == -1 or int(m.d(u)["atk"]) > int(m.d(best)["atk"])):
			best = u
	if best == -1:
		return {}
	var out := virtual_unit(p)
	out["atk"] = int(m.d(best)["atk"])
	out["def"] = int(m.d(best)["def"])
	out["type"] = String(m.d(best)["type"])
	out["worth"] = w.virtual_worth * float(out["atk"] + out["def"]) / float(w.virtual_atk + w.virtual_def)
	return out


## Whether record `t` is protected: a back-row unit with a living unit of its side in front.
static func _protected(s: Dictionary, t: Dictionary) -> bool:
	if int(t["row"]) != 1:
		return false
	for o in s["units"]:
		if o["alive"] and int(o["p"]) == int(t["p"]) and int(o["slot"]) == int(t["col"]):
			return true
	return false


## The living unit record protected by front-row record `t`, or {}.
static func behind(s: Dictionary, t: Dictionary) -> Dictionary:
	if int(t["row"]) != 0 or int(t["slot"]) < 0:
		return {}
	for o in s["units"]:
		if o["alive"] and int(o["p"]) == int(t["p"]) and int(o["slot"]) == GameCore.behind_slot(int(t["slot"])):
			return o
	return {}


static func _alive_count(s: Dictionary, p: int) -> int:
	var n := 0
	for o in s["units"]:
		if o["alive"] and int(o["p"]) == p:
			n += 1
	return n


## Legal targets of attacker record `a` (records; {} for the direct attack).
static func targets(s: Dictionary, a: Dictionary) -> Array:
	var q := 1 - int(a["p"])
	var out := []
	var any := false
	for t in s["units"]:
		if not t["alive"] or int(t["p"]) != q:
			continue
		any = true
		if a["infil"] or not _protected(s, t):
			out.append(t)
	var lures := out.filter(func(t): return t["taunt"])
	if not lures.is_empty():
		out = lures
	if not any or a["direct"]:
		out.append({})
	return out


static func _survives(t: Dictionary, a: Dictionary) -> bool:
	if t["imm30"] and int(a["atk"]) >= CardScripts.HIGH_ATK_IMMUNE:
		return true
	if t["imm_earth"] and String(a["type"]) == "Earth":
		return true
	return t["guarded"] or int(t["eternal"]) > 0


## Battle result of `a` attacking `t` ({} = direct): {"a_dies", "t_dies", "dmg_def", "dmg_att"}.
static func outcome(s: Dictionary, a: Dictionary, t: Dictionary) -> Dictionary:
	var burn := int(a["burn"])
	if t.is_empty():
		return {"a_dies": false, "t_dies": false, "dmg_def": 0 if a["nodmg"] else int(a["atk"]), "dmg_att": burn}
	var av := int(a["atk"])
	var def_atk: bool = String(t["stance"]) == "atk"
	var dv := int(t["atk"]) if def_atk else int(t["def"])
	match BattleOps.advantage(String(a["type"]), String(t["type"])):
		1: av += int(s["bonus"][int(a["p"])])
		-1: dv += int(s["bonus"][int(t["p"])])
	var r := BattleOps.battle_result(av, dv, def_atk, a["pierce"], a["nodmg"])
	return {"a_dies": r["a_dies"] and not _survives(a, t), "t_dies": r["t_dies"] and not _survives(t, a),
		"dmg_def": r["dmg_opp"], "dmg_att": int(r["dmg_you"]) + burn}


## Value to the attacker of the result `r` of `a` attacking `t`.
func attack_value(s: Dictionary, a: Dictionary, t: Dictionary, r: Dictionary, unused: Array) -> float:
	var q := 1 - int(a["p"])
	var v := 0.0
	if r["t_dies"]:
		v += float(t["worth"])
		var b := behind(s, t)
		if not b.is_empty():
			v += w.expose_w * float(b["worth"])
		if _alive_count(s, q) == 1:
			# The last unit falls: the attackers still to come may strike directly.
			var rest := 0.0
			for o in unused:
				if o != a and not o["nodmg"]:
					rest += float(o["atk"])
			v += w.hpw * w.open_field_w * rest
	if r["a_dies"]:
		v -= float(a["worth"])
	v += w.hpw * float(int(r["dmg_def"]) - int(r["dmg_att"]))
	# The killing blow (only once: the battle goes on past 0 HP to count the rest of the damage, see battle()).
	if int(s["hp"][q]) > 0 and int(r["dmg_def"]) >= int(s["hp"][q]):
		v += w.lethal
	if a["blind"]:
		v *= w.blind_share                 # Blind: the target is random
	# Economy of force: of two equal results, the weaker attacker goes first, so the stronger one
	# is left for the target only it can beat (break the guard with the small unit).
	return v - w.economy * float(a["atk"])


## Attackers of side `p` for a stage. now: the current Battle Phase (Attack stance, not attacked yet, not Paralysed);
## else its next turn (it may change stance). Paralyse counts down at the end of its controller's turn, so a unit
## Paralysed now attacks next turn only when it belongs to the side to move (`s["active"]`) and has 1 stack left; the
## other side's misses its whole next turn even with 1.
func attackers(s: Dictionary, p: int, now: bool, virtual: bool) -> Array:
	var out := []
	for o in s["units"]:
		if not o["alive"] or int(o["p"]) != p or o["locked"]:
			continue
		if now:
			if String(o["stance"]) != "atk" or o["attacked"] or int(o["para"]) > 0:
				continue
		else:
			var left := int(o["para"])
			if p == int(s["active"]):
				left -= 1
			if left > 0:
				continue
		out.append(o)
	if virtual and s.has("next") and s["next"].has(p):
		if int(s["free"][p]) > 0 and not s["next"][p].is_empty():
			out.append(s["next"][p].duplicate())
	elif virtual:
		for i in mini(w.virtual_count, int(s["free"][p])):
			out.append(virtual_unit(p))
	return out


## Plays one side's battle greedily. apply: change the snapshot (dead units, HP, attackers' stance). It goes on past
## the defender's 0 HP (the damage beyond it is counted), ending only when no attack is worth making or the attacking
## side itself is at 0 HP.
## Returns {"value": total attack value to side p, "dmg": HP dealt, "taken": HP lost, "kills", "losses"}.
func battle(s: Dictionary, p: int, now: bool, virtual: bool, apply: bool) -> Dictionary:
	var q := 1 - p
	var unused := attackers(s, p, now, virtual)
	var summoned := unused.filter(func(o): return o["virtual"])
	var res := {"value": 0.0, "dmg": 0, "taken": 0, "kills": 0, "losses": 0}
	var hp: Array = s["hp"]
	var saved := []
	if not apply:
		saved = [hp.duplicate()]
		for o in s["units"]:
			saved.append([o, o["alive"], o["eternal"], o["stance"]])
	while not unused.is_empty():
		var best_v := w.min_gain
		var best_a: Dictionary = {}
		var best_t: Dictionary = {}
		var best_r: Dictionary = {}
		for a in unused:
			for t in targets(s, a):
				var r := outcome(s, a, t)
				var v := attack_value(s, a, t, r, unused)
				if v > best_v:
					best_v = v
					best_a = a
					best_t = t
					best_r = r
		if best_a.is_empty():
			break
		unused.erase(best_a)
		best_a["fought"] = true
		res["value"] += best_v
		best_a["stance"] = "atk"
		if best_r["t_dies"]:
			best_t["alive"] = false
			res["kills"] += 1
		elif not best_t.is_empty() and (best_t["guarded"] or int(best_t["eternal"]) > 0) and _would_die(s, best_a, best_t):
			best_t["eternal"] = maxi(0, int(best_t["eternal"]) - (0 if best_t["guarded"] else 1))
		if best_r["a_dies"]:
			best_a["alive"] = false
			res["losses"] += 1
		hp[q] = int(hp[q]) - int(best_r["dmg_def"])
		hp[p] = int(hp[p]) - int(best_r["dmg_att"])
		res["dmg"] += int(best_r["dmg_def"])
		res["taken"] += int(best_r["dmg_att"])
		# The battle goes on past the defender's 0 HP, so every attack the side would make still counts (the damage past
		# 0 HP scores on BotBrain.hp_value's curve, the units it destroys are gone): stopping at the lethal blow would hide
		# the damage an Attack-stance unit leaks, and with it the stances that survive. Only the attacking side's own 0 HP
		# (Burn, a lost battle) ends it.
		if int(hp[p]) <= 0:
			break
	if not apply:
		s["hp"] = saved[0]
		for i in range(1, saved.size()):
			var e: Array = saved[i]
			e[0]["alive"] = e[1]
			e[0]["eternal"] = e[2]
			e[0]["stance"] = e[3]
		return res
	# The units the side was expected to summon stay on its board (in a free zone, front row
	# first; in Defense if they did not attack), so the follow-up turn meets them.
	for v in summoned:
		if not v["alive"]:
			continue
		var slot := _free_slot(s, p)
		if slot == -1:
			break
		v["virtual"] = false
		v["slot"] = slot
		v["col"] = GameCore.slot_col(slot)
		v["row"] = GameCore.slot_row(slot)
		if not v.get("fought", false):
			v["stance"] = "def"
		s["units"].append(v)
	return res


## First free unit zone of side p in the snapshot (front row first), or -1.
static func _free_slot(s: Dictionary, p: int) -> int:
	var used := {}
	for o in s["units"]:
		if o["alive"] and int(o["p"]) == p:
			used[int(o["slot"])] = true
	for slot in GameCore.UNIT_SLOTS:
		if not used.has(slot):
			return slot
	return -1


## Whether `t` would be destroyed by `a` without its Eternal / guard (so Eternal is consumed).
static func _would_die(s: Dictionary, a: Dictionary, t: Dictionary) -> bool:
	var plain: Dictionary = t.duplicate()
	plain["eternal"] = 0
	plain["guarded"] = false
	plain["imm30"] = false
	plain["imm_earth"] = false
	return outcome(s, a, plain)["t_dies"]
