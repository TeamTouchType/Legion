extends RefCounted
## FROZEN COPY of BotStance as of 0.8.27 (bot v3, 19 Dec 2026), for the arenas only: the baseline bot v4 is measured against.
## Never shipped (tests/ is not exported), never edited.
const V3Weights = preload("res://tests/perf/bot_baseline_v3/v3_bot_weights.gd")
## Quick stance rules of the bot, from public board data only: the best attack one unit could make (offense: the units
## the bot means to attack with when it has no plan), and the stance of a unit summoned deep in a look-ahead
## (summon_stance). The whole-board reading of a stance is V3Brain.evaluate's, through V3Forecast.


## Best attack `u` could make right now: {"value", "target" (-2 = none, -1 = direct), "why"}. The
## result against each legal target (battle_preview: what is destroyed, plus part of the unit it protected, and the
## Damage both ways), never below 0 (a bad attack is not made) and capped so one unit cannot dominate.
static func offense(m: MatchEngine, u: int, w: V3Weights) -> Dictionary:
	var best := {"value": 0.0, "target": -2, "why": "no useful attack"}
	if m.status_count(u, "paralyse") > 0:
		best["why"] = "paralysed"
		return best
	# A card lock (Zorath, Tritu, Owlbear Druid, Dragon Rider) means it has no attack to value.
	var locked := m.attack_locked_reason(u)
	if locked != "":
		best["why"] = locked
		return best
	var q: int = 1 - int(m.cards[u]["ctl"])
	for t in m.attack_targets(u):
		var pv := m.battle_preview(u, t)
		var v := 0.0
		var why := ""
		if t == -1:
			v = w.offense_hp * w.offense_direct * float(pv["dmg_opp"]) - w.offense_hp * float(pv["dmg_you"])
			if int(pv["dmg_opp"]) >= int(m.players[q]["hp"]):
				v += w.offense_lethal
			why = "direct %d dmg" % int(pv["dmg_opp"])
		else:
			if pv["t_dies"]:
				v += _worth(m, t, w)
				var behind: int = m.protected_by(t)
				if behind != -1:
					v += w.offense_protected * _worth(m, behind, w)
			if pv["a_dies"]:
				v -= _worth(m, u, w)
			v += w.offense_hp * float(int(pv["dmg_opp"]) - int(pv["dmg_you"]))
			why = "%s %s" % [pv["outcome"], m.name_of(t)]
		if v > float(best["value"]):
			best = {"value": minf(v, w.offense_cap), "target": t, "why": why}
	return best


static func _worth(m: MatchEngine, u: int, w: V3Weights) -> float:
	return w.offense_unit + w.offense_atk * float(m.atk_of(u)) + w.offense_def * float(m.def_of(u))


## The stance for unit `u`, which seat `me` is summoning by an effect or from the Extra Deck in
## the prompt window, when the bot answers without trying both stances on a copy (deep in a look-ahead). "atk" unless
## an opposing unit that can attack would beat `u` in Attack stance (its ATK, with type advantage, above `u`'s): then
## "def", since in Defense `u` either holds or is destroyed for no damage, while in Attack it is destroyed and its
## controller takes the excess. Still "atk" when `u` has a winning attack of its own this turn (its controller's
## Setup Phase, a Battle Phase still to come): then it strikes first. An unknown unit is "atk".
static func summon_stance(m: MatchEngine, u: int, me: int) -> String:
	if not m.cards.has(u):
		return "atk"
	var q := 1 - me
	var beaten_in_atk := false
	for e in m.field_units(q):
		if m.status_count(e, "paralyse") > 0 or m.attack_locked_reason(e) != "":
			continue
		if _clash(m, e, q, u, me, m.atk_of(u)) > 0:
			beaten_in_atk = true
			break
	if not beaten_in_atk:
		return "atk"
	return "atk" if _wins_an_attack_now(m, u, me) else "def"


## Battle value of `a` (seat pa) minus that of `b` (seat pb) defending with `b_value`, with the type-advantage bonus
## on the advantaged side (BattleOps.battle_values for a unit not on the Field yet). Above 0: `a` beats `b`.
static func _clash(m: MatchEngine, a: int, pa: int, b: int, pb: int, b_value: int) -> int:
	var av := m.atk_of(a)
	var dv := b_value
	match BattleOps.advantage(m.unit_type(a), m.unit_type(b)):
		1: av += m.type_bonus(pa)
		-1: dv += m.type_bonus(pb)
	return av - dv


## Whether `u`, summoned now by seat `me`, could still make a winning attack this turn: it is `me`'s turn before the
## Battle Phase (not the first turn of the game) and `u` beats an opposing unit that is not Protected in its current
## stance, or the opposing Field is empty.
static func _wins_an_attack_now(m: MatchEngine, u: int, me: int) -> bool:
	if m.active != me or m.phase != MatchEngine.PHASE_MAIN1 or m.turn <= 1:
		return false
	var q := 1 - me
	var foes := m.field_units(q)
	if foes.is_empty():
		return true
	for t in foes:
		if m.is_protected(t):
			continue
		var held := m.atk_of(t) if String(m.cards[t]["stance"]) == "atk" else m.def_of(t)
		if _clash(m, u, me, t, q, held) > 0:
			return true
	return false
