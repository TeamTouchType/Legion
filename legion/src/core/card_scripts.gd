class_name CardScripts
extends RefCounted
## Declarative behaviour for every card, keyed by stable card id.
## Each entry may contain:
##   flags:     passive keywords checked by the engine (e.g. "direct_attack")
##   on:        triggered abilities [{when, scope, text, filter, ops}]
##   abilities: manual abilities [{label, opt (once per turn), cost {ap, hp}, cond, ops}]
##   spell:     ops resolved when the Spell is cast/activated
##   trap:      {when, column, power_only, by_effect, by_opponent, cond, ops}
##   aura:      continuous stat modifiers [{to, atk, def, cond, filter}]
##   fusion:    material requirements, one dict per material
##   impl:      "full" | "partial"; notes: why partial
## Cards absent from the table (other than effectless Basic Units) are UNIMPLEMENTED
## and are shown as such in the UI and the support ledger.

static var _table: Dictionary = {}


static func get_entry(id: int) -> Dictionary:
	if _table.is_empty():
		_table = _build()
	return _table.get(id, {})


static func is_implemented(id: int) -> bool:
	var d := CardDB.get_def(id)
	if d["category"] == "basic_unit":
		return true
	return not get_entry(id).is_empty()


static func support_status(id: int) -> String:
	var d := CardDB.get_def(id)
	if d["category"] == "basic_unit":
		return "full"
	var e := get_entry(id)
	if e.is_empty():
		return "unimplemented"
	return e.get("impl", "full")


## Continuous stat modifiers currently applying to unit `uid`. Recomputed on every read.
static func auras_for(g, uid: int) -> Array:
	var out := []
	var p: int = g.cards[uid]["ctl"]
	for p2 in [0, 1]:
		for src in g.field_units(p2) + g.power_cards(p2):
			if g.is_debilitated(src):
				continue
			var entry := get_entry(g.cards[src]["id"])
			var auras: Array = entry.get("aura", [])
			for ai in auras.size():
				var a: Dictionary = auras[ai]
				if _aura_applies(g, src, uid, a):
					var f: Dictionary = g.make_frame(src, p2, [], "")
					# Owner, 14 Dec 2026 (#25): the source card's id and which of its auras ("fx"), for the details pane.
					out.append({"atk": g.eval_num(f, a.get("atk", 0)), "def": g.eval_num(f, a.get("def", 0)), "src": g.name_of(src),
						"id": int(g.d(src)["id"]), "fx": "aura %d" % ai})
	return out


static func _aura_applies(g, src: int, uid: int, a: Dictionary) -> bool:
	var sp: int = g.cards[src]["ctl"]
	var f: Dictionary = g.make_frame(src, sp, [], "")
	if a.has("cond") and not g.eval_cond(f, a["cond"]):
		return false
	match a["to"]:
		"self":
			if uid != src: return false
		"adjacent":
			if g.cards[src]["zone"] != "unit" or not (uid in g.adjacent_units(src)): return false
		"protector":
			if g.protector_of(src) != uid: return false
		"protector_dragon":
			if g.protector_of(src) != uid or g.unit_race(uid) != "Dragon": return false
		"own_units":
			if g.cards[uid]["ctl"] != sp: return false
		"opp_units":
			if g.cards[uid]["ctl"] == sp: return false
	if a.has("filter") and not g._matches(f, uid, a["filter"]):
		return false
	return true


# ---------------------------------------------------------------- op helpers

static func ch(sel: Dictionary, as_name: String = "t", optional: bool = false, prompt: String = "", chooser: String = "") -> Dictionary:
	var op := {"op": "choose", "sel": sel, "as": as_name, "optional": optional}
	if prompt != "":
		op["prompt"] = prompt
	if chooser != "":
		op["chooser"] = chooser               # "opp": the opponent chooses (Yamata's On Destruction)
	return op


static func st(target, s: String, n = 1) -> Dictionary:
	return {"op": "status", "target": target, "s": s, "n": n}


## Reveal the target set Spells/Traps (owner, 10 Dec 2026 b #9: not a status; EffectOps._op_reveal).
static func rv(target) -> Dictionary:
	return {"op": "reveal", "target": target}


## Status on "the Unit that Destroyed it": skipped when the destroyer was not a unit on the Field.
static func by_unit_st(s: String, n) -> Dictionary:
	return {"op": "status", "target": "event.by", "s": s, "n": n, "unit_only": true}


static func all_(sel: Dictionary, as_name: String = "all") -> Dictionary:
	return {"op": "all", "sel": sel, "as": as_name}


static func yes(prompt: String) -> Dictionary:
	return {"op": "confirm", "prompt": prompt}


static func need(var_name: String) -> Dictionary:
	return {"op": "require", "var": var_name}


static func hp(who: String, n) -> Dictionary:
	return {"op": "hp", "who": who, "n": n}


static func trig(when: String, ops: Array, scope: String = "self", text: String = "") -> Dictionary:
	return {"when": when, "ops": ops, "scope": scope, "text": text if text != "" else when.replace("_", " ")}


static func abil(label: String, ops: Array, opt: bool = true, cost: Dictionary = {}) -> Dictionary:
	return {"label": label, "ops": ops, "opt": opt, "cost": cost}


## 2026-11-10: the on-card Transform action of a unit whose Transform condition is a state (`cond`); `then` is
## what its Transform text does after transforming. MatchEngine._op_transform; validated as a Summon (Setup or
## Recovery Phase only). A unit whose Transform condition is "At the start of your turn" has
## `transform_at_start` in its entry instead and is asked at the start of the turn.
## 2026-11-18: `pre` are the ops of a Transform cost paid before transforming ("You can lose 2 AP to
## Transform", "take 8 HP Damage to Transform"); a leading choice in it is cancellable. `cost` is checked
## when the action is validated (MatchEngine._ability_check: enough AP) and is paid by `pre`, not again.
static func transform_abil(cond: Dictionary, then: Array = [], pre: Array = [], cost: Dictionary = {}) -> Dictionary:
	var a := {"label": TRANSFORM_LABEL, "ops": pre + [{"op": "transform", "then": then}], "opt": false, "cost": cost, "transform": true}
	if not cond.is_empty():
		a["cond"] = cond
	return a


const TRANSFORM_LABEL := "Transform this unit"
## 2026-12-09 batch 4: the on-card Transform action of a Power (a Domain Tesseract base).
const TRANSFORM_POWER_LABEL := "Transform this Power"


static func tag_team(ops: Array) -> Array:
	return [{"op": "require", "cond": {"other_in_column": true}}] + ops


## Short on-card button labels for activated abilities (F02-04). The full label stays in
## the card details. Unlisted labels fall back to a derived "Apply <Status>" / prefix form.
const SHORT_LABELS := {
	"Lose 1 AP: summon a unit with 20 ATK or less from your Spent in this column": "Revive (1 AP)",
	"Change this unit's Type: all Mage units become it": "Change Type",
	"Apply 6 Burn to a unit": "Apply Burn",
	"Apply 1 Pierce to a unit": "Apply Pierce",
	"Take 8 Damage: +8 ATK or destroy a Spell/Trap": "Blood Price",
	"Exhaust this unit: opponent takes 10 Damage x Shield": "Shield Strike",
	"Lose 1 AP: destroy a Trap with Reveal": "Break Trap",
	"Apply 1 Paralyse and 4 Burn to a unit in this column": "Paralyse + Burn",
	"Apply 4 Burn to a unit in this column": "Apply Burn",
	"Apply 1 Pierce to this unit": "Gain Pierce",
	"Apply 1 Cleanse or 10 Burn to a unit": "Cleanse or Burn",
	"Exhaust this unit: Fusion Summon (Field and/or Spent)": "Fusion (Exhaust)",
	"Fusion Summon (Field), then destroy this unit": "Fusion (Destroy)",
	"Fusion Summon (Field)": "Fusion Summon",
	"Lose 1 AP: Fusion Summon (Field)": "Fusion (1 AP)",
	"Destroy a unit with a Rune": "Break Rune",
	"Apply 4 Poison to a unit in this column": "Apply Poison",
	"Apply 1 Infiltrate to a unit": "Apply Infiltrate",
	"Change this unit's Type (Water/Fire/Earth/Lightning)": "Change Type",
	"Apply 1 Curse to a unit with the same Type": "Apply Curse",
	"Apply 1 Paralyse to a unit in this column": "Apply Paralyse",
	"Your opponent's units lose 4 ATK": "Weaken Foes",
	"Take 2 Damage: apply Reveal to a Spell or Trap": "Reveal (2 HP)",
	"Apply 1 Paralyse to a unit": "Apply Paralyse",
	"Apply 1 Retain to a card in your Hand": "Apply Retain",
	"Exhaust a unit you control: destroy a unit": "Exhaust & Destroy",
	"Heal 4 HP or your opponent takes 4 Damage": "Heal or Drain",
	"Change Stance of your opponent's unprotected units": "Topple Foes",
	"Apply 1 Infiltrate and 1 Nimble to a unit": "Infiltrate, Nimble",   # F02-04: at most 18 characters
	"Discard a card to draw a card": "Discard & Draw",
	"Discard a unit to gain +1 AP": "Discard for AP",
	"Switch ATK/DEF of all units until end of turn": "Switch ATK/DEF",
	"Summon a Basic Unit from Draw to an adjacent zone": "Call Basic Unit",
	"Change this unit's Race: all your units become it": "Change Race",
	"Summon a Water unit from Spent in this column": "Revive Water",
	"Apply 3 Poison to a unit": "Apply Poison",
	"Change Type (Physical/Light/Dark)": "Change Type",
	"Apply 1 Nimble to all your units": "Nimble All",
	"Lose 1 AP: Heal 10 HP": "Heal 10 (1 AP)",
	"Exhaust the unit this protects: +1 Shield and +1 AP": "Exhaust Ward",
	"Apply 10 Burn, 4 Poison or 1 Curse to a unit": "Afflict",
	"Reveal a Spell or Trap": "Reveal",   # #9 (10 Dec 2026 b): Reveal is no status ("Apply Reveal" before)
	"Apply 1 Debilitate to a unit in this column": "Apply Debilitate",
	"Draw a card, then discard a card": "Draw & Discard",
	"Apply 1 Debilitate to a unit": "Apply Debilitate",
	"Apply 1 Infiltrate to this unit": "Gain Infiltrate",
	"Take 10 Damage: destroy a unit with lower ATK": "Execute (10 HP)",
	"Destroy a Power (+1 AP if it is yours)": "Break Power",
	"Double this unit's Debuffs and give them to a unit": "Spread Debuffs",

	"Transform this unit": "Transform",
	"Take 6 Damage: move a Rune": "Move Rune (6 HP)",
	"Switch the ATK/DEF of an opponent's unprotected unit in this column": "Switch ATK/DEF",
	"Apply 1 of any Buff to a unit": "Any Buff",
	"Apply 1 of any Debuff to a unit": "Any Debuff",
	"Apply 1 Debilitate to a unit with higher ATK": "Debilitate Higher",
	"Apply 1 Pierce and 1 Infiltrate to this unit": "Pierce, Infiltrate",
	"Take 10 Damage: add a card from Draw to Hand": "Search (10 HP)",
	"Draw a card": "Draw",
	"Destroy a Revealed card": "Break Revealed",
	"Add a Water unit from Draw to Hand": "Find Water Unit",
	"Destroy the unit protecting this: +1 Shield and +1 AP": "Sacrifice Guard",
	"Apply 1 Cleanse or 6 Burn to a unit": "Cleanse or Burn",
	"Take 2 Damage: apply 1 Paralyse to a unit": "Paralyse (2 HP)",
	"Exhaust the unit this protects: +1 Shield and +4 ATK": "Exhaust Ward",
	"Paralyse this unit: destroy a unit with lower ATK": "Execute",
	"Apply 4 Medic to this unit": "Gain Medic",
	"Apply 1 Cleanse to a unit": "Apply Cleanse",
	# 2026-11-24 sheet (changed cards).
	"Lose 1 AP: destroy a Revealed Spell or Trap": "Break Spell/Trap",
	"One of your opponent's units loses 4 ATK": "Weaken Foe",
	"Apply 1 Curse or 1 Debilitate to a unit with the same Type": "Curse/Debilitate",
	"Apply 1 Debilitate and 4 Poison to a unit in this column": "Debilitate, Poison",
	"Add a Spell from Draw or Spent to Hand": "Find Spell",
	"Apply 1 Cleanse or 8 Burn to a unit": "Cleanse or Burn",
	"Add an Earth unit from Draw or Spent to Hand": "Find Earth Unit",
	"Take 8 Damage: destroy a Power, or Retain a card that costs 1 AP less": "Power or Retain",
	"Take 8 Damage: destroy a Spell or Trap, or a unit gains +8 ATK": "Blood Price",
	"Paralyse and Rune this unit: destroy a unit with lower ATK": "Execute",
	# 2026-12-03 sheet.
	"Apply 1 Rune to a unit": "Apply Rune",
	# 2026-12-07c sheet.
	"Exhaust a unit in this column: +4 ATK": "Exhaust & Empower",
	"Destroy an adjacent Basic Unit: +4 ATK/DEF": "Consume Basic",
	# 2026-12-08 sheet.
	"Apply 1 Curse and 1 Blind to a unit in this column": "Curse + Blind",
	"Exhaust an adjacent unit: +4 ATK": "Exhaust & Empower",
	"Take 8 Damage: destroy a Power, or Retain a card in Hand": "Power or Retain",
	"Destroy a Spell or Trap": "Break Spell/Trap",
	"Move a Rune": "Move Rune",
	"Apply 1 Curse to a unit in this column": "Apply Curse",
	# 2026-12-09 sheet.
	"Apply 1 Nimble to this unit, then Reveal or Infiltrate by row": "Nimble Strike",
	"Apply 1 Nimble to your units in this column": "Nimble Column",
	"Take 2 Damage: Reveal a Spell or Trap, or Infiltrate your unit": "Spy (2 HP)",
	"Apply 6 Burn to your units: Heal 10 HP": "Burn for Heal",
	"Apply 1 Rune and 1 Paralyse to a unit": "Rune + Paralyse",
	"Apply 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse to a unit": "Apply a Status",
	# 2026-12-09 batch 4 sheet.
	"Transform this Power": "Transform",
	"Lose 1 AP: apply 2 Rune to this unit": "Gain Rune (1 AP)",
	"Add an Earth unit from Draw to Hand": "Find Earth Unit",
	# 2026-12-10 (b) sheet: the Domain Tesseract lines (the deleted versions' abilities, named by their line).
	"Fire: deal 6 Damage, heal 6 HP": "Fire Drain",
	"Light: Reveal all Spells and Traps": "Reveal All",
	"Physical: move a card to the top of Draw": "Top of Draw",
	"God: take 10 Damage, a unit gains +10 ATK": "Empower (10 HP)",
}


## A short summary of what effect steps `ops` do, for choices that list effects (owner, 9 Dec 2026, batch 4: the
## trigger order buttons read "Travelwarden (Add 1 Rune)", not what set the trigger off): the first two effects
## that say something ("Add 4 Medic", "Apply 2 Blind", "Draw 1", "Destroy", "Add to Hand", "Gain 1 AP", "+8 ATK",
## "Summon"), joined by ", "; "" when none does (the caller falls back to the trigger's own text).
static func effect_summary(ops: Array) -> String:
	var parts: Array[String] = []
	_summarise(ops, parts)
	return ", ".join(parts.slice(0, 2))


static func _summarise(ops: Array, parts: Array[String]) -> void:
	for op in ops:
		if parts.size() >= 2 or not (op is Dictionary):
			return
		var line := _op_summary(op)
		if line != "" and not (line in parts):
			parts.append(line)
		for k in ["then", "ops", "yes", "no"]:
			if op.get(k) is Array:
				_summarise(op[k], parts)


static func _op_summary(op: Dictionary) -> String:
	match String(op.get("op", "")):
		"status":
			var n = op.get("n", 1)
			var nm := CardDB.status_name(String(op.get("s", "")))
			var count := ("%d " % int(n)) if (n is int or n is float) else ""
			return ("Add %s%s" if String(op.get("target", "")) == "self" else "Apply %s%s") % [count, nm]
		"draw":
			return "Draw %d" % int(op.get("n", 1)) if (op.get("n", 1) is int or op.get("n", 1) is float) else "Draw"
		"destroy":
			return "Destroy"
		"move":
			match String(op.get("to", "")):
				"hand": return "Add to Hand"
				"spent": return "Send to Spent"
				"exhaust": return "Exhaust"
				"draw": return "Return to Draw"
			return "Move"
		"ap":
			if not (op.get("n", 0) is int or op.get("n", 0) is float):
				return "AP"
			var a := int(op.get("n", 0))
			return ("Gain %d AP" % a) if a > 0 else ("Lose %d AP" % -a)
		"hp":
			if not (op.get("n", 0) is int or op.get("n", 0) is float):
				return "HP"
			var h := int(op.get("n", 0))
			return ("Heal %d" % h) if h > 0 else ("Deal %d damage" % -h)
		"stat":
			var bits: Array[String] = []
			for k in ["atk", "def"]:
				if op.get(k) is int or op.get(k) is float:
					bits.append("%+d %s" % [int(op[k]), k.to_upper()])
			return " / ".join(bits)
		"summon", "fusion":
			return "Summon"
		"stance":
			return "Change stance"
		"negate":
			return "Negate"
		"take_control":
			return "Take control"
	return ""


static func short_label(label: String) -> String:
	if SHORT_LABELS.has(label):
		return SHORT_LABELS[label]
	var re := RegEx.new()
	re.compile("^Apply [0-9]+ ([A-Za-z]+) to ")
	var m := re.search(label)
	if m != null:
		return "Apply " + m.get_string(1)
	if label.length() <= 18:
		return label
	var head := label.split(":")[0]
	return head if head.length() <= 18 else head.substr(0, 17) + "…"


const COL_OTHER := {"kind": "unit", "side": "self", "column": true, "not_self": true}
## Spirit, the Virtuous (20, 2026-11-10): "apply 1 of any Buff to a Unit" ($u). Retain is left out: it
## only acts on a card in Hand.
const ANY_BUFF := [
	{"label": "1 Shield", "ops": [{"op": "status", "target": "$u", "s": "eternal", "n": 1}]},
	{"label": "1 Pierce", "ops": [{"op": "status", "target": "$u", "s": "pierce", "n": 1}]},
	{"label": "1 Cleanse", "ops": [{"op": "status", "target": "$u", "s": "cleanse", "n": 1}]},
	{"label": "1 Medic", "ops": [{"op": "status", "target": "$u", "s": "medic", "n": 1}]},
	{"label": "1 Infiltrate", "ops": [{"op": "status", "target": "$u", "s": "infiltrate", "n": 1}]},
	{"label": "1 Nimble", "ops": [{"op": "status", "target": "$u", "s": "nimble", "n": 1}]},
]
## Heretic of the Divine Order (201, 2026-11-17): "apply 1 of any Debuff to a Unit" ($u). Reveal is left out: it
## acts on a Spell/Trap.
const ANY_DEBUFF := [
	{"label": "1 Burn", "ops": [{"op": "status", "target": "$u", "s": "burn", "n": 1}]},
	{"label": "1 Paralyse", "ops": [{"op": "status", "target": "$u", "s": "paralyse", "n": 1}]},
	{"label": "1 Curse", "ops": [{"op": "status", "target": "$u", "s": "curse", "n": 1}]},
	{"label": "1 Poison", "ops": [{"op": "status", "target": "$u", "s": "poison", "n": 1}]},
	{"label": "1 Blind", "ops": [{"op": "status", "target": "$u", "s": "blind", "n": 1}]},
	{"label": "1 Debilitate", "ops": [{"op": "status", "target": "$u", "s": "debilitate", "n": 1}]},
]
const GOD_SUMMON := [{"op": "status", "target": "self", "s": "eternal", "n": 1}, {"op": "status", "target": "self", "s": "cleanse", "n": 1}]
const GOD_DESTROY := [{"op": "cost_perm", "target": "self", "n": 1}]


## The Souls' On Summon (160, 202, 204-206, 208, 209): 1 Eternal and 1 Cleanse to each Adjacent `type` Unit of
## the Soul's controller.
## 2026-11-24 (owner): to ONE Adjacent `type` Unit the controller chooses ("an Adjacent Water Unit"); nothing
## happens (and nothing is asked) while there is none.
static func soul_summon(type: String) -> Array:
	var pick := ch({"kind": "unit", "side": "self", "adjacent": true, "type": type}, "u", false, "Apply 1 Shield and 1 Cleanse to an adjacent %s unit." % type)
	pick["quiet"] = true
	return [pick, need("u"), st("$u", "eternal"), st("$u", "cleanse")]


## 2026-11-24 (owner): "If this Unit is Sacrificed or Tributed: you can apply `n` `s` to a Unit" (Sparky 74, Alasdair the Invoker
## 15, Radablast 77, Magentric 69, Avatar 14, Silver Cosmic Dragon 31): optional and targeted, any unit on the
## Field (the unit just summoned with it included), as Bronze Salaman's (186). Replaces the old automatic
## `tribute_bonus` on the Fusion/Arcane unit summoned.
static func tributed_apply(s: String, n: int = 1) -> Dictionary:
	return trig("tribute_or_sacrifice", [ch({"kind": "unit"}, "u", true, "Apply %d %s to a unit?" % [n, CardDB.status_name(s)]), st("$u", s, n)],
		"self", "sacrificed or tributed")


## Gord, Monk of Bravery (39, 2026-11-24): "cannot be Destroyed by Battle with a Unit with 22 ATK or more" (was 30).
## Read by the `battle_immune_high_atk` flag checks (EffectEngine.destroy, BattleOps._battle_survives, BotForecast).
const HIGH_ATK_IMMUNE := 22


## Tag Team - F, J and W (9, 11, 10; 2026-11-24): "Once per turn: you can apply 1 Debilitate to a Unit in this Column."
## 2026-12-08 sheet: F (9) applies 1 Paralyse and J (11) 1 Curse instead; W (10) keeps Debilitate.
static func col_debilitate(s: String = "debilitate") -> Dictionary:
	return abil("Apply 1 %s to a unit in this column" % CardDB.status_name(s), [ch({"kind": "unit", "column": true}, "u"), st("$u", s)])


## Soul of Crashing Ocean (160, 2026-12-03 sheet): the cancellable choice of one Divine Serpent part (`id`) into var
## `v`, Exhausted as part of the Transform cost.
static func _serpent_cost(id: int, v: String, part: String) -> Dictionary:
	var c := ch({"kind": "unit", "side": "self", "card_id": id}, v, false, "Exhaust Divine Serpent - %s to Transform." % part)
	c["cancellable"] = true
	return c


static func _build() -> Dictionary:
	var t := {}

	# ------------------------------------------------------------ Units
	# 2026-10-17 database: the Tag Team searches moved between IDs; each is keyed by stable ID.
	# 2026-10-18: every search is optional ("you can"); the discount lasts until the end of the turn.
	# L (6): optional Trap search. B (7): optional Spell search (its Cleanse is gone).
	t[6] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["trap"]}, "c", true, "Add a Trap from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	t[7] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["spell"]}, "c", true, "Add a Spell from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Fusion Summon using Units in this Column as Tribute (sources "column").
	# 2026-11-18: an optional Power search with -1 AP this turn (replaces the column Fusion Summon), as t[6]/t[7].
	t[8] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	# F (9): optional same-Cost unit search with -1 AP this turn. 2026-10-18 On Destroy: every
	# unit (both sides) in its column whose current cost is 1 or lower; Extra Deck units have none.
	t[9] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "cost_eq": {"cost_of": "$col"}}, "c", true, "Add a unit with the same Cost from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}])),
		], "abilities": [col_debilitate("paralyse")]}   # 2026-12-08 sheet: once per turn 1 Paralyse in this column (was Debilitate)
	# W (10): optional same-Race unit search with -1 AP this turn (2026-10-18 adds "you can").
	# On Destroy: every Spell/Trap in its column, both sides, revealed or not.
	t[10] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "race_eq": "$col"}, "c", true, "Add a unit with the same Race from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}])),
		], "abilities": [col_debilitate()]}   # 2026-11-24: no On Destruction; once per turn a Debilitate in this column
	# J (11): optional same-Type unit search with -1 AP this turn (a typeless partner matches nothing).
	# 2026-10-18 On Destroy: destroy a Power (either side; mandatory when one exists).
	t[11] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "type_eq": "$col"}, "c", true, "Add a unit with the same Type from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}])),
		], "abilities": [col_debilitate("curse")]}   # 2026-12-08 sheet: once per turn 1 Curse in this column (was Debilitate)
	t[12] = {"on": [trig("summoned", tag_team([yes("Draw a card and gain +1 AP?"), {"op": "draw", "n": 1}, {"op": "ap", "n": 1}]))],
		# 2026-11-03: 1 AP (was 2), and only a unit with 20 ATK or less (printed ATK, as in any pile).
		# 2026-12-03 sheet: once per turn (was unlimited).
		"abilities": [abil("Lose 1 AP: summon a unit with 20 ATK or less from your Spent in this column", [
			ch({"kind": "spent", "side": "self", "unit_card": true, "atk_max": 20}, "u", false, "Summon a unit with 20 ATK or less from your Spent into this column."),
			{"op": "summon", "target": "$u", "place": "column", "stance": "choose"}], true, {"ap": 1})]}
	# 2026-10-18: Dark by default. The Type change is one-shot: this unit and every Mage unit on the
	# Field (both sides) become the chosen Type and keep it until something changes it again.
	t[13] = {"abilities": [abil("Change this unit's Type: all Mage units become it", [{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"},
			{"op": "set_type", "target": "self", "var": "ty"}, all_({"kind": "unit", "race": "Mage", "not_self": true}), {"op": "set_type", "target": "$all", "var": "ty"}])],
		"on": [trig("destroyed", [yes("Change an opponent's unit to a Type of your choosing?"), ch({"kind": "unit", "side": "opp"}, "u"), need("u"),
			{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"}, {"op": "set_type", "target": "$u", "var": "ty"}])]}
	# 2026-11-10: transformation-only (Edwin, 16). No On Summon; "If you Destroy an opponent's Unit: apply 1
	# Rune to a Unit."; On Destruction 10 Burn to the unit that destroyed it.
	# 2026-11-17 (design/card-database-update-2026-11-17.md): On Summon "Apply 1 Debilitate to a Unit." (owner note); 20/10.
	# 2026-11-24: no On Summon; "If this Unit is Sacrificed or Tributed: you can apply 1 Eternal to a Unit."
	t[14] = {"on": [tributed_apply("eternal"),
		trig("destroyed_opp_unit", [ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")], "mine", "you destroyed an opponent's unit"),
		trig("destroyed", [by_unit_st("burn", 10)])]}
	# 2026-11-03: when tributed (from the Field, undebilitated) for a Fusion or Arcane summon, the
	# unit summoned gets 1 Pierce as it lands (the Magentric hook).
	# 2026-11-17 (design/card-database-update-2026-11-17.md): a Spell activated (either side) gives it 1 Rune; tributed: 1 Pierce to the unit summoned.
	# 2026-11-24: a Trap activated (either side) gives it 1 Rune (was a Spell); Sacrificed or Tributed: you can apply 1
	# Pierce to a Unit (was automatic, on the unit summoned).
	# 2026-12-09 batch 4 sheet: the Trap-activated Rune is gone; once per turn "You can lose -1 AP to apply 2 Rune to this
	# Unit."; Transform "If you Arcane Summon: you can Transform this Unit." back into Alasdair the Inventor (40), as the
	# Inventor's Fusion Summon mark (owner: "alaisdar transforms back into his base version when the condition is met").
	var invoker_mark := trig("any_summoned", [{"op": "mark", "name": "arcane_summoned"}], "mine", "you Arcane Summoned")
	invoker_mark["filter"] = {"event_category": "arcane"}
	t[15] = {"on": [invoker_mark, tributed_apply("pierce")],
		"abilities": [abil("Lose 1 AP: apply 2 Rune to this unit", [st("self", "rune", 2)], true, {"ap": 1}),
			transform_abil({"self_mark": "arcane_summoned"})]}
	# L11 (2026-11-05): Loak (19) and Mimic (95) also take the copied unit's art while on the Field ("art").
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Debilitate (was Eternal); it copies ATK/DEF only (not the Race); On Destruction an
	# optional Eternal to a Mage unit in its column.
	# 2026-12-08 sheet: 1 Curse (was Debilitate), then the copy.
	t[19] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "opp", "unprotected": true, "column": true}, "u", false, "Choose an opponent's unprotected unit in this column."),
		need("u"), st("$u", "curse"), {"op": "copy_stats", "from": "$u", "art": true}]),
		trig("destroyed", [ch({"kind": "unit", "race": "Mage", "column": true}, "u", true, "Apply 1 Shield to a Mage unit in this column?"), st("$u", "eternal")])]}
	t[20] = {"on": [trig("summoned", [{"op": "copy_all_buffs"}]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 of any Buff to a unit?"), need("u"),
			{"op": "mode", "options": ANY_BUFF, "optional": true}])],
		"aura": [{"to": "self", "atk": {"count": {"kind": "unit", "side": "opp"}, "mul": 4}, "def": {"count": {"kind": "unit", "side": "opp"}, "mul": 4}}]}
	# 2026-11-03: every unit the opponent summons (any kind of summon) while Shen is on the Field
	# permanently loses 10 ATK.
	# 2026-11-18: the Gods are transformation-only 3-cost Units (each the form of a Soul) that cannot be Tributed or
	# Sacrificed ("no_tribute": never a Fusion/Arcane/Spirit material nor sacrificed; EffectEngine.cannot_be_tributed).
	# The old Eternal + Cleanse On Summon (GOD_SUMMON) is gone. Shen (from 209): +6 ATK/DEF per card in both
	# players' Exhaust piles (was +8, own pile).
	# 2026-11-24: On Summon 1 Cleanse on itself; +4 ATK/DEF per card in both Exhaust piles (was +6).
	# 2026-12-03 (owner): "permanently" is for the rest of this Duel: the -10 ATK survives the unit leaving the Field
	# (`until` "game").
	# 2026-12-07 sheet: no On Summon Cleanse; "If this Unit is in Defence Stance: Units your opponent Summons lose -8
	# ATK" (was -10 permanently, any stance). No duration is stated, so it lasts while that unit is on the Field.
	t[21] = {"flags": ["no_tribute"], "on": [
			trig("any_summoned", [{"op": "if", "cond": {"self_def": true}, "then": [{"op": "stat", "target": "event.unit", "atk": -8}]}],
				"theirs", "your opponent summoned a unit")],
		"aura": [{"to": "self", "atk": {"pile": "exhaust", "who": "both", "mul": 4}, "def": {"pile": "exhaust", "who": "both", "mul": 4}}]}
	# Owner, 11 Dec 2026 (#12): in Attack Stance the effect does not apply, so it does not trigger at all (no trigger
	# bounce and sound, no log line); the `if` stays as the check at resolution (as Grandmother Kaya's filter, 170).
	t[21]["on"][0]["filter"] = {"self_def": true}
	t[22] = {"flags": ["adjacent_no_attack", "no_tribute"], "on": [trig("destroyed", [hp("self", 8)])]}   # 2026-11-24: On Destruction Heal 8
	# Auric (from 206). 2026-11-24: no On Summon; take 8 Damage, then either Destroy a Spell/Trap or a Unit (any, chosen)
	# gains +8 ATK (was this Unit). 2026-12-03 sheet: the gain no longer says "permanently": it lasts while that unit
	# is on the Field (as every ATK/DEF change without a stated duration).
	t[23] = {"flags": ["no_tribute"],
		"abilities": [abil("Take 8 Damage: destroy a Spell or Trap, or a unit gains +8 ATK", [{"op": "mode", "options": [
			{"label": "Destroy a Spell or Trap", "ops": [ch({"kind": "backrow", "spell_trap": true}, "u"), {"op": "destroy", "target": "$u"}]},
			{"label": "A unit gains +8 ATK", "ops": [ch({"kind": "unit"}, "g", false, "Choose a unit to gain +8 ATK."), {"op": "stat", "target": "$g", "atk": 8}]}]}], true, {"hp": 8})]}
	# Neva (from 208): On Summon 1 Eternal on itself.
	t[161] = {"flags": ["no_tribute"], "on": [trig("summoned", [st("self", "eternal")]), trig("start_turn", [st("self", "eternal")], "own_turn", "start of turn")],
		"abilities": [abil("Exhaust this unit: opponent takes 10 Damage x Shield", [{"op": "let", "as": "e", "n": {"status": "eternal", "of": "self"}},
			{"op": "move", "target": "self", "to": "exhaust", "cost": true}, hp("opp", {"value": "$e", "mul": -10})])]}
	# 2026-12-09 sheet: no On Summon; once per turn 1 Nimble to itself, then by its row: Front Row, Reveal one of the
	# opponent's set Spells/Traps; Back Row, 1 Infiltrate to itself.
	t[24] = {"abilities": [abil("Apply 1 Nimble to this unit, then Reveal or Infiltrate by row", [st("self", "nimble"),
		{"op": "if", "cond": {"self_front": true}, "then": [ch({"kind": "facedown", "side": "opp"}, "u", false, "Reveal one of your opponent's Spells or Traps."), rv("$u")]},
		{"op": "if", "cond": {"self_front": false}, "then": [st("self", "infiltrate")]}])]}
	t[25] = {"on": [trig("summoned", [all_({"kind": "unit", "basic": true, "unprotected": true}), {"op": "destroy", "target": "$all"}])]}
	# Tag Team - C, 2026-11-24: its On Destruction is gone. 2026-12-03 sheet: the search is optional ("you can add").
	t[26] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "cost_eq": 0}, "c", true, "Add a 0-cost card from Draw to Hand?"), {"op": "move", "target": "$c", "to": "hand"}])),
		]}
	t[27] = {"on": [trig("summoned", [st("self", "infiltrate")]), trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Dragon", "cost_max": 1, "not_self": true}, "u", true, "Summon a 1-cost or lower Dragon from Spent to this zone?"),
		need("u"), {"op": "summon", "target": "$u", "place": "orig", "stance": "choose"}])]}
	t[28] = {"on": [trig("summoned", [ch({"kind": "spent", "side": "self", "race": "Beast", "cost_max": 1}, "u", true, "Summon a 1-cost or lower Beast from Spent into this column?"),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}])]}
	t[29] = {"on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true, "column": true, "revealed": false}, "u", true, "Reveal a Spell or Trap in this column?"), rv("$u")])],
		# 2026-11-24: a Spell/Trap with Reveal (was a Trap).
		"abilities": [abil("Lose 1 AP: destroy a Revealed Spell or Trap", [ch({"kind": "backrow", "spell_trap": true, "revealed": true}, "u"), {"op": "destroy", "target": "$u"}], true, {"ap": 1}),
		transform_abil({"self_mark": "eternal_applied"})]}
	# 2026-11-24: On Summon an optional Retain on a unit in your Hand (no Draw-to-Spent cost any more).
	t[30] = {"on": [trig("summoned", [ch({"kind": "hand", "side": "self", "unit_card": true}, "h", true, "Apply 1 Retain to a unit in your Hand?"), st("$h", "retain")]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "unit_card": true, "not_self": true}, "u", true, "Move a unit from Spent to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Silver Cosmic Dragon (2026-11-24): Fusion Summon using Units you Control (as Magentric); Sacrificed or Tributed: you
	# can apply 1 Eternal to a Unit. The On Summon Pierce and the On Destruction Medic are gone.
	# 2026-12-03 sheet: the Fusion Summon is once per turn (was unlimited).
	t[31] = {"on": [tributed_apply("eternal")], "abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	t[32] = {"on": [trig("summoned", [ch({"kind": "power"}, "u", true, "Destroy a Power?"), {"op": "destroy", "target": "$u"}])],   # 2026-11-24: optional
		"abilities": [abil("Apply 1 Paralyse and 4 Burn to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "paralyse"), st("$u", "burn", 4)])]}
	t[33] = {"abilities": [abil("Apply 4 Burn to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "burn", 4)])]}
	t[34] = {"aura": [{"to": "self", "def": 10, "cond": {"protecting": true}}]}   # 2026-11-24: +10 DEF while Protecting a Unit (was +6 DEF to adjacent units)
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Battle Komodo -> Angered Komodo (199) -> Bloodlust Komodo (200): once it has destroyed a
	# unit (a mark kept until it transforms) it may Transform in its controller's Setup or Recovery Phase.
	# 2026-11-24: Battle Komodo has no On Summon Pierce any more.
	t[35] = {"on": [trig("destroyed_opp_unit", [{"op": "mark", "name": "destroyed_unit"}], "self", "destroyed a unit")],
		"abilities": [transform_abil({"self_mark": "destroyed_unit"})]}
	# 2026-11-18: Angered Komodo's Pierce is an On Summon (was a once-per-turn ability); Bloodlust Komodo's Pierce
	# and Infiltrate likewise.
	t[199] = {"on": [trig("summoned", [st("self", "pierce")]), trig("destroyed_opp_unit", [{"op": "mark", "name": "destroyed_unit"}], "self", "destroyed a unit")],
		"abilities": [transform_abil({"self_mark": "destroyed_unit"})]}
	t[200] = {"on": [trig("summoned", [st("self", "pierce"), st("self", "infiltrate")])]}
	# 2026-11-10: a Fusion (Warrior Unit + Fire Unit); +2 ATK per Burn.
	# 2026-11-18: On Summon you Heal 6 HP (was 6 Burn to every unit); the ability's Burn is 6 (was 5).
	t[36] = {"fusion": [{"race": "Warrior"}, {"type": "Fire"}], "on": [trig("summoned", [hp("self", 6)]),
		trig("destroyed", [yes("Lose 1 AP next turn to revive Dante at the start of your next turn?"),
			{"op": "ap", "n": -1, "next_turn": true, "payment": true}, {"op": "delay_revive"}])],
		# 2026-11-24: 8 Burn (was 6).
		"abilities": [abil("Apply 1 Cleanse or 8 Burn to a unit", [ch({"kind": "unit"}, "u"),
			{"op": "mode", "options": [{"label": "1 Cleanse", "ops": [st("$u", "cleanse")]}, {"label": "8 Burn", "ops": [st("$u", "burn", 8)]}]}])],
		"aura": [{"to": "self", "atk": {"status": "burn", "of": "self", "mul": 2}}]}
	# 2026-11-24: On Summon 1 Pierce (was 2); +10 ATK while Protecting (was +8).
	t[37] = {"on": [trig("summoned", [st("self", "pierce")]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Warrior", "not_self": true}, "u", true, "Add a Warrior unit from Spent to Hand?"), {"op": "move", "target": "$u", "to": "hand"}])],
		# 2026-11-03: +8 ATK while it is Protecting a unit (the front unit shielding one behind it);
		# it used to be +10 while Protected by one.
		"aura": [{"to": "self", "atk": 10, "cond": {"protecting": true}}],
		# 2026-11-10: Transform into Solomon, the Tyrannical (181). 2026-12-03b sheet (owner, FB-15): "If your
		# 'Tyrant's Lantern' affects this Unit" (was: has Burn and ATK above its base).
		"abilities": [transform_abil({"self_lantern": true})]}
	# 2026-11-10: On Summon Reveal a Spell/Trap (was destroy a revealed card); -4 per adjacent unit; Unaffected
	# by Trap Effects (was no Buffs / gains); once per turn destroy a card with Reveal.
	t[38] = {"flags": ["trap_immune"], "on": [trig("summoned", [ch({"kind": "backrow", "revealed": false}, "u", true, "Reveal a Spell or Trap?"), rv("$u")])],
		"abilities": [abil("Destroy a Revealed card", [ch({"kind": "field_card", "revealed": true}, "u", false, "Destroy a Revealed card."), {"op": "destroy", "target": "$u"}])],
		"aura": [{"to": "self", "atk": {"count": {"kind": "unit", "side": "self", "adjacent": true}, "mul": -4}, "def": {"count": {"kind": "unit", "side": "self", "adjacent": true}, "mul": -4}}]}
	t[39] = {"flags": ["battle_immune_high_atk"]}   # 2026-11-24: a Unit with 22 ATK or more (HIGH_ATK_IMMUNE; was 30)
	# 2026-11-24: Debilitate (was Paralyse). 2026-12-08 sheet: 1 Debilitate (was 2).
	t[67] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 1 Debilitate to a unit in this column?"), st("$u", "debilitate")])],
		# 2026-11-16 (owner): this unit is exhausted BEFORE the Fusion Summon, so the Fusion unit may take its
		# zone ("should allow you to summon in the place it is"). An exhaust placed before the fusion is a
		# cost (F04-22): it is paid with the committing stance, and the unit is then never a material.
		# 2026-12-03 sheet: once per turn (was unlimited).
		# Owner 3 Dec 2026 (design/owner-feedback-2026-12-03.md FB-9): it may use itself as a material.
		# Rule chosen: Void Basilisk ends Exhausted either way. Not a material: it is exhausted first, as
		# the cost (16 Nov ruling unchanged, its zone takes the Fusion unit). A material: the cost skips it,
		# it is Tributed from the Field like any Field material (to Spent, with its tribute / leave
		# triggers), then "then Exhaust this Unit" moves it from Spent to Exhaust right after the Fusion
		# unit lands (before the Fusion unit's On Summon).
		"abilities": [abil("Exhaust this unit: Fusion Summon (Field and/or Spent)", [{"op": "move", "target": "self", "to": "exhaust", "from_field": true, "unless_material": true},
			{"op": "fusion", "sources": ["field", "spent"], "self_material": true,
				"then": [{"op": "move", "target": "self", "to": "exhaust", "from_zones": ["spent"]}]}], true)]}
	# 2026-11-03: Fusion Summon first, then this unit is destroyed. Owner, 3 Nov: it may be one of the
	# materials itself; then the destruction does not happen.
	# 2026-12-03 sheet: once per turn (was unlimited).
	t[68] = {"abilities": [abil("Fusion Summon (Field), then destroy this unit", [{"op": "fusion", "sources": ["field"],
		"then": [{"op": "destroy", "target": "self", "keep_going": true}]}], true)]}
	# 2026-11-03: the On Summon is an optional 1 Cleanse on an adjacent unit; when tributed, the
	# Fusion or Arcane unit summoned gets 1 Cleanse (was 2 Pierce).
	# 2026-11-24: Sacrificed or Tributed: you can apply 1 Cleanse to a Unit (was automatic, on the unit summoned).
	# 2026-12-03 sheet: Magentric's and Alasdair's (40) Fusion Summons are once per turn (were unlimited).
	t[69] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Cleanse to an adjacent unit?"), st("$u", "cleanse")]), tributed_apply("cleanse")],
		"abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	# 2026-12-07b (owner): Alasdair the Inventor -> Alasdair the Invoker (15). "If you Fusion Summon: you can Transform this
	# Unit": like the Komodos, a Fusion Summon by its controller while it is on the Field marks it (kept until it
	# transforms), and it may then Transform in its controller's Setup or Recovery Phase.
	var alasdair_mark := trig("any_summoned", [{"op": "mark", "name": "fusion_summoned"}], "mine", "you Fusion Summoned")
	alasdair_mark["filter"] = {"event_category": "fusion"}
	t[40] = {"on": [alasdair_mark],
		"abilities": [abil("Lose 1 AP: Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true, {"ap": 1}),
			transform_abil({"self_mark": "fusion_summoned"})]}
	# 2026-12-03 sheet: "If this Unit moves Zone: this Unit gains +6 ATK" (no longer "permanently": while on the Field).
	# 2026-12-08 sheet: once per turn 1 Curse and 1 Blind to a Unit in this Column (was 1 Debilitate).
	t[70] = {"on": [trig("summoned", [st("self", "nimble", 3)]), trig("moved", [{"op": "stat", "target": "self", "atk": 6}])],
		"abilities": [abil("Apply 1 Curse and 1 Blind to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "curse"), st("$u", "blind")])]}
	# 2026-11-24: any Unit moving Zone (either side, this one included) gives it 4 Medic (was 3, when it moved itself).
	t[71] = {"on": [trig("own_unit_moved", [st("self", "medic", 4)], "any", "a unit moved zone")], "abilities": [abil("Apply 1 Nimble to a unit", [ch({"kind": "unit"}, "u"), st("$u", "nimble")])]}
	t[72] = {"aura": [{"to": "self", "def": 16, "cond": {"self_front": true}}, {"to": "self", "atk": 16, "cond": {"self_front": false}}],
		# 2026-11-24: no longer moves at the end of the turn; at the start of your turn apply 1 Nimble to a Unit.
		"on": [trig("summoned", [st("self", "nimble")]), trig("start_turn", [ch({"kind": "unit"}, "u", false, "Apply 1 Nimble to a unit."), st("$u", "nimble")], "own_turn", "start of turn"),
			trig("destroyed", [ch({"kind": "unit", "side": "self"}, "u", true, "Move a unit to an adjacent zone?"), need("u"), {"op": "move_unit", "target": "$u", "to": "adjacent"}])]}
	# 2026-11-17 (design/card-database-update-2026-11-17.md): On Summon you can destroy a card with Reveal; its guard (warrior_guard) now exhausts it.
	# 2026-11-24: On Summon you can apply Reveal to a Spell/Trap in this Column (was destroy a card with Reveal).
	t[73] = {"flags": ["warrior_guard"], "on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true, "column": true, "revealed": false}, "u", true, "Reveal a Spell or Trap in this column?"), rv("$u")])]}
	t[74] = {"on": [tributed_apply("rune")]}   # 2026-11-24: you can apply 1 Rune (was a mandatory Infiltrate)
	# 2026-11-10: Transform into Avatar of the Flame Spirit (14). 2026-12-03b sheet (owner, FB-15): "If your
	# 'Tyrant's Lantern' affects this Unit" (was: has Burn and ATK above its base).
	t[16] = {"on": [trig("destroyed_opp_unit", [st("self", "rune")], "mine", "you destroyed an opponent's unit")],
		"abilities": [transform_abil({"self_lantern": true})]}
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Pickpocket of the Marked Claw: take 6 Damage to move a Rune.
	t[17] = {"abilities": [abil("Take 6 Damage: move a Rune", [ch({"kind": "unit", "has_status": "rune"}, "r", false, "Remove a Rune from a unit."),
		{"op": "unstatus", "target": "$r", "s": "rune", "n": 1}, ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")], true, {"hp": 6})]}
	t[18] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 1 Paralyse to a unit in this column?"), st("$u", "paralyse")]),
		trig("destroyed_opp_unit", [st("self", "rune", {"cost_of": "event.victim"})], "self", "destroyed an opponent's unit")]}
	t[75] = {"on": [trig("own_unit_moved", [st("self", "rune")], "any", "a unit moved zone")]}   # 2026-11-24: any Unit (was your own)
	# 2026-11-03: a new optional On Summon, 10 Poison on a unit in this column (either side).
	t[76] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 7 Poison to a unit in this column?"), st("$u", "poison", 7)]),
		trig("any_sacrificed", [ch({"kind": "unit"}, "u", true, "A unit was sacrificed: apply 1 Rune to a unit?"), st("$u", "rune")], "any", "a unit was sacrificed")]}
	# 2026-11-03: when tributed, the Fusion or Arcane unit summoned gets 1 Infiltrate.
	# 2026-11-24: a Spell activated (either side) gives it 1 Rune (was a Trap); Sacrificed or Tributed: you can apply 1
	# Infiltrate to a Unit (was automatic, on the unit summoned).
	t[77] = {"on": [trig("spell_activated", [st("self", "rune")], "any", "a Spell was activated"), tributed_apply("infiltrate")]}
	# 2026-11-24: On Summon 5 Medic on itself (was 1 Cleanse); the ability adds 1 Debilitate to the 4 Poison.
	t[78] = {"on": [trig("summoned", [st("self", "medic", 5)]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Dragon", "not_self": true}, "u", true, "Add a Dragon unit from Spent to Hand?"), {"op": "move", "target": "$u", "to": "hand"}])],
		"abilities": [abil("Apply 1 Debilitate and 4 Poison to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "debilitate"), st("$u", "poison", 4)])]}
	# Akakaiju (2026-11-24): On Summon you can change the Stance of an opponent's Unit in this Column; once per turn add a
	# Spell from Spent or Draw to Hand. The On Destruction Reveal is gone.
	# 2026-12-08 sheet: On Summon "You can apply 1 Infiltrate to a Unit." (any unit; was a Stance change in this column).
	t[79] = {"on": [trig("summoned", [ch({"kind": "unit"}, "u", true, "Apply 1 Infiltrate to a unit?"), st("$u", "infiltrate")])],
		"abilities": [abil("Add a Spell from Draw or Spent to Hand", [ch({"kind": "spent_or_draw", "side": "self", "category": ["spell"]}, "c", false, "Add a Spell from Draw or Spent to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	t[99] = {"on": [trig("summoned", [ch({"kind": "spent", "side": "self", "unit_card": true}, "u", true, "Move a unit from your Spent to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}   # 2026-11-24: optional
	t[100] = {"on": [trig("destroyed", [by_unit_st("paralyse", 2)])]}
	t[102] = {"abilities": [
		abil("Change this unit's Type (Water/Fire/Earth/Lightning)", [{"op": "declare_type", "types": ["Water", "Fire", "Earth", "Lightning"], "as": "ty"}, {"op": "set_type", "target": "self", "var": "ty"}]),
		# 2026-11-24: 1 Curse or 1 Debilitate.
		abil("Apply 1 Curse or 1 Debilitate to a unit with the same Type", [ch({"kind": "unit", "type": "$self_type"}, "u"),
			{"op": "mode", "options": [{"label": "1 Curse", "ops": [st("$u", "curse")]}, {"label": "1 Debilitate", "ops": [st("$u", "debilitate")]}]}])]}
	# 2026-11-03: while Protected by a Dragon unit it cannot be in Attack stance: it is put in Defense
	# stance and cannot change back to Attack while protected (EffectEngine.enforce_stance_locks).
	# 2026-12-07 sheet: that Dragon Unit gains +10 ATK/DEF (was +10 ATK).
	# 2026-12-09 sheet: once per turn "You can apply 1 Nimble to your Units in this Column." (this one included).
	t[135] = {"flags": ["rider_no_attack"], "aura": [{"to": "protector_dragon", "atk": 10, "def": 10}],
		"abilities": [abil("Apply 1 Nimble to your units in this column", [all_({"kind": "unit", "side": "self", "column": true}), st("$all", "nimble")])]}
	# 2026-11-24: optional, from Spent or Draw.
	t[150] = {"flags": ["no_defense"], "on": [trig("summoned", [ch({"kind": "spent_or_draw", "side": "self"}, "u", true, "Move a card from Draw or Spent to the top of Draw?"), {"op": "move", "target": "$u", "to": "draw_top"}]),
		trig("tribute_or_sacrifice", [{"op": "ap", "n": 1}])]}
	t[162] = {"flags": ["direct_attack"], "on": [trig("destroyed", [by_unit_st("blind", 1)]),
		trig("sacrificed", [{"op": "cost_perm", "target": "self", "n": 1}])]}
	# L23 (2026-11-05): Spawn (155) transforms into Larva (156), which transforms into Siphonophore (157). The
	# chain is card data (cards.json `transforms_into`); MatchEngine asks at the start of the turn
	# (`transform_at_start`). 2026-11-10: no Eternal on Summon any more (a transformation is a Summon).
	t[155] = {"transform_at_start": true, "aura": [{"to": "protector", "atk": 6}]}
	t[156] = {"transform_at_start": true, "abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1},
			ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."), {"op": "move", "target": "$h", "to": "spent"}])],
		"aura": [{"to": "protector", "atk": 6}]}
	# 2026-11-18: the protected bonus is +6 ATK/DEF to Adjacent Units (was ATK only).
	t[157] = {"abilities": [abil("Draw a card", [{"op": "draw", "n": 1}])],
		"aura": [{"to": "adjacent", "atk": 6, "def": 6, "cond": {"protected": true}}]}
	# 2026-10-18: after the 30 Damage, every 'Divine Serpent' unit you control (this one too) is destroyed.
	# 2026-11-10: the 30-damage combo is gone. Soul transforms into The Great Leviathan (197) while you Control
	# Head (158), Body (159) and Tail (196), then Exhausts one of each.
	# 2026-11-24: Head and Tail swapped effects. Head: once per turn an opponent's unit loses 4 ATK. Body: +6 DEF.
	# 2026-12-03 sheet: the loss no longer says "permanently": it lasts while that unit is on the Field.
	t[158] = {"abilities": [abil("One of your opponent's units loses 4 ATK", [ch({"kind": "unit", "side": "opp"}, "u"), {"op": "stat", "target": "$u", "atk": -4}])]}
	t[159] = {"aura": [{"to": "adjacent", "def": 6}]}
	# 2026-12-03 sheet: "you can Exhaust those 3 Units to Transform this Unit": the three are chosen (cancellable)
	# and Exhausted as the cost, before it transforms (was: exhausted after the transformation).
	t[160] = {"on": [trig("summoned", soul_summon("Water"))],
		"abilities": [transform_abil({"count": {"kind": "unit", "side": "self", "card_id": 158}, "min": 1, "and": [
				{"count": {"kind": "unit", "side": "self", "card_id": 159}, "min": 1},
				{"count": {"kind": "unit", "side": "self", "card_id": 196}, "min": 1}]}, [],
			[_serpent_cost(158, "h", "Head"), _serpent_cost(159, "b", "Body"), _serpent_cost(196, "l", "Tail"),
			{"op": "move", "target": "$h", "to": "exhaust"}, {"op": "move", "target": "$b", "to": "exhaust"}, {"op": "move", "target": "$l", "to": "exhaust"}])]}
	# Divine Serpent - Tail (new 2026-11-10). 2026-11-24: the Head's old ability, once per turn 1 Paralyse in this column.
	t[196] = {"abilities": [abil("Apply 1 Paralyse to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "paralyse")])]}
	# The Great Leviathan (new 2026-11-10, transformation-only from Soul): On Summon destroys every Spell, Trap and
	# Power (both sides, set cards included), then Eternal and Cleanse on itself; a second attack per turn
	# while the opponent controls a unit (BattleOps._second_attack_ok).
	# 2026-11-18: cannot be Tributed or Sacrificed (no_tribute). Its destruction of every Spell/Trap/Power is one
	# effect for Mithral Dome (192): one destroy op over both lists ("and"), so the Dome answers it as a whole.
	# 2026-12-03 sheet: Eternal and Cleanse on itself first, then the destruction (was the other way round).
	t[197] = {"flags": ["second_attack", "no_tribute"], "on": [trig("summoned", GOD_SUMMON + [all_({"kind": "backrow"}, "st"), all_({"kind": "power"}, "pw"),
			{"op": "destroy", "target": "$st", "and": "$pw"}])]}

	# ------------------------------------------------------------ Spells
	t[80] = {"spell": [all_({"kind": "unit"}), st("$all", "nimble")]}
	t[81] = {"spell": [all_({"kind": "unit"}), st("$all", "blind")]}
	t[82] = {"spell": [{"op": "fusion", "sources": ["field"]}]}
	t[41] = {"spell": [ch({"kind": "hand", "side": "self", "not_self": true}, "h", false, "Apply 1 Retain to a card in your Hand."), st("$h", "retain"), {"op": "ap", "n": 1, "next_turn": true}]}
	t[42] = {"spell": [{"op": "ambush"}]}
	t[43] = {"spell": [{"op": "swap_all"}]}
	t[154] = {"spell": [{"op": "reversal"}]}
	t[83] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")]}
	# 2026-12-10 sheet, two new Spells. Impale (251): "Your opponent's Unit loses - 8 ATK/DEF." Crush (252): "Your
	# opponent's Unit with 20 ATK or more loses - 4 ATK." One of the opponent's Units (Protected ones too), chosen; no
	# duration is stated, so the loss lasts while that unit is on the Field (the stat op's default). Not castable
	# without a target (a leading required choice).
	t[251] = {"spell": [ch({"kind": "unit", "side": "opp"}, "u", false, "Your opponent's unit loses 8 ATK/DEF."), {"op": "stat", "target": "$u", "atk": -8, "def": -8}]}
	t[252] = {"spell": [ch({"kind": "unit", "side": "opp", "atk_min": 20}, "u", false, "Your opponent's unit with 20 ATK or more loses 4 ATK."), {"op": "stat", "target": "$u", "atk": -4}]}
	t[84] = {"spell": [ch({"kind": "unit", "def_max": 14}, "u", false, "Destroy a unit with 14 DEF or less."), {"op": "destroy", "target": "$u"}]}   # 2026-12-03: 14 (was 16; 20 before 2026-11-24)
	# Into the Void (101) / Equaliser (136), 2026-12-03 sheet: "If this Spell leaves the Field: Exhaust this Spell" (was
	# "sent from the Field to Spent"). The same: a Spell only ever leaves the Field (or limbo, resolving) to Spent.
	t[101] = {"flags": ["exhaust_on_spent"], "spell": [ch({"kind": "spent", "side": "opp"}, "u", false, "Exhaust a card from your opponent's Spent."), {"op": "move", "target": "$u", "to": "exhaust"}]}
	# 2026-12-07c sheet (K6): "Change the Stance of an opponent's Unit." One unit the caster chooses, any opponent's
	# unit under the normal targeting rules (was every Unprotected one).
	# 2026-12-08 sheet: "Change one of your opponent's Units to Defence Stance." Only an Attack-stance unit can be changed
	# to Defence, so only those are targets (protected ones too); not castable without one.
	t[104] = {"spell": [ch({"kind": "unit", "side": "opp", "stance": "atk"}, "u", false, "Change one of your opponent's units to Defence Stance."), {"op": "stance", "target": "$u"}]}
	t[136] = {"flags": ["exhaust_on_spent"], "spell": [all_({"kind": "unit", "atk_min": 20}), {"op": "destroy", "target": "$all"}]}   # 2026-12-03: 20 (was 16)
	t[138] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Cleanse to a unit."), st("$u", "cleanse"),
		ch({"kind": "unit"}, "v", false, "Apply 1 Curse to a unit."), st("$v", "curse")]}
	# L9 (owner, 2026-11-05): the caster picks the empty zone on their side for it, as when placing a
	# summon (a lead choice: after the target, before the cost, cancellable).
	t[180] = {"spell": [ch({"kind": "unit", "side": "opp", "atk_max": 16}, "u", false, "Take control of an opponent's unit with 16 ATK or less."),
		{"op": "pick_slot", "zone": "unit", "as": "cslot", "for": "$u"}, {"op": "take_control", "target": "$u", "slot": "$cslot"}]}
	# 2026-11-10 (Street Venom): the Spell itself permanently costs 1 AP more each time it is activated.
	# 2026-12-03 sheet: "If this Spell leaves the Field: this Spell permanently costs +1 AP" (`cost_up_on_leave`,
	# GameCore.move_to_pile): used, negated or destroyed while set alike.
	t[182] = {"flags": ["cost_up_on_leave"], "spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Blind and 1 Infiltrate to a unit; it gains +10 ATK until the end of this turn."),
		st("$u", "blind"), st("$u", "infiltrate"), {"op": "stat", "target": "$u", "atk": 10, "until": "turn"}]}
	t[152] = {"spell": [ch({"kind": "power"}, "u", false, "Destroy a Power."), {"op": "destroy", "target": "$u"}]}
	# A Great Heist (new 2026-11-10): take control of an opponent's Power. 2026-11-18: only until the end of this
	# turn, then it returns to its owner (MatchEngine._return_power).
	t[193] = {"spell": [ch({"kind": "power", "side": "opp"}, "u", false, "Take control of an opponent's Power until the end of this turn."), {"op": "take_power", "target": "$u", "until": "turn"}]}

	# ------------------------------------------------------------ Traps
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Energy Capture answers the opponent applying a Rune or Arcane Summoning; 2 Runes.
	t[85] = {"trap": {"when": ["rune_applied", "summon"], "arcane_summon_only": true, "ops": [ch({"kind": "unit"}, "u", false, "Apply 2 Rune to a unit."), st("$u", "rune", 2)]}}
	t[86] = {"trap": {"when": "destroyed", "by_opponent": true, "ops": [ch({"kind": "unit"}, "u", false, "Apply 6 Medic to a unit."), st("$u", "medic", 6)]}}
	# 2026-11-03: "Destroy an opponent's card": any card the opponent has on the Field (Unit, Spell/Trap, Power).
	t[87] = {"trap": {"when": "card_destroyed", "by_effect": true, "ops": [ch({"kind": "field_card", "side": "opp"}, "u", false, "Destroy an opponent's card."), {"op": "destroy", "target": "$u"}]}}
	# 2026-11-03 (replaces C-03): "If your opponent's Unit in this Column declares an Attack". The attacker's
	# column is the Trap's column (column i faces column i), whatever its target, a direct attack included.
	# 2026-12-03 sheet (Dimensional Redirect 45 / Conversion 47): only while the opponent has 3 or more Units; the
	# "this Trap permanently costs +1 AP" clause is gone.
	var opp_3_units := {"count": {"kind": "unit", "side": "opp"}, "min": 3}
	t[45] = {"trap": {"when": "attack", "attacker_column": true, "cond": opp_3_units, "ops": [hp("opp", {"stat": "atk", "of": "event.attacker", "mul": -1})]}}
	# 2026-12-03 sheet: "If your opponent has 3 or more Units and declares an Attack" (was 4 or more cards).
	t[46] = {"trap": {"when": "attack", "cond": opp_3_units, "ops": [all_({"kind": "unit", "side": "opp", "stance": "atk"}), {"op": "destroy", "target": "$all"}]}}
	# 2026-11-03: the same trigger as Magic Cylinder; its cost is 1 (owner ruling, in the data).
	t[47] = {"trap": {"when": "attack", "attacker_column": true, "cond": opp_3_units, "ops": [hp("self", {"stat": "atk", "of": "event.attacker"})]}}
	# 2026-11-10: every unit of the opponent permanently loses 10 ATK (was one chosen unit, -20).
	# 2026-12-03 sheet: ONE of the opponent's units (chosen) loses 4 ATK for each of the opponent's units, counted as
	# it resolves; no stated duration, so while that unit is on the Field.
	t[48] = {"trap": {"when": "summon", "cond": opp_3_units, "ops": [
		ch({"kind": "unit", "side": "opp"}, "u", false, "Choose one of your opponent's units: it loses 4 ATK for each of their units."),
		{"op": "stat", "target": "$u", "atk": {"count": {"kind": "unit", "side": "opp"}, "mul": -4}}]}}
	# 2026-11-10: only a Summon in this card's column; 2 Paralyse to all their units in that column.
	t[49] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true}), st("$all", "paralyse", 2)]}}
	# 2026-11-10: only an attack on a unit in this card's column (Emergency Evade, Defensive Rally).
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Emergency Evade: an attack on an Unprotected unit in this column; Eternal to the attacked unit.
	# 2026-12-09 batch 4 sheet: an Attack on any Unit in this Column (no longer only an Unprotected one); 1 Shield and 1
	# Paralyse to the Attacked Unit.
	t[50] = {"trap": {"when": "attack", "target_column": true, "ops": [st("event.target", "eternal"), st("event.target", "paralyse")]}}
	t[51] = {"trap": {"when": "attack", "target_column": true, "ops": [all_({"kind": "unit", "side": "self", "column": true}), {"op": "stat", "target": "$all", "def": 8, "until": "turn"}]}}
	# Trap Hole of Suppression / of Spikes (new 2026-11-10): a Summon in this card's column.
	t[194] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true}), st("$all", "debilitate")]}}
	t[195] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true, "atk_max": 10}), {"op": "destroy", "target": "$all"}]}}
	# Owner, 18 Dec 2026 (#14): it cannot be activated while its controller has no Unit (there is no ATK to take).
	t[103] = {"trap": {"when": "summon", "cond": {"count": {"kind": "unit", "side": "self"}, "min": 1}, "ops": [{"op": "let", "as": "low", "n": {"min_atk": {"kind": "unit", "side": "self"}}}, {"op": "stat", "target": "event.card", "atk": {"value": "$low", "mul": -1}}]}}
	# 2026-10-18: no longer negates. It destroys the card whose effect was activated (a resolving
	# Spell counts) and the effect still resolves; going from Field to Spent raises its own cost.
	# 2026-12-03 sheet: "Choose one: negate the activation; Destroy that card." (destroying it, the effect still
	# resolves); "If this Trap leaves the Field: Exhaust this Trap" (`exhaust_on_spent`; the permanent +1 AP is gone).
	# Destroying is offered only while that card is on the Field or resolving.
	# 2026-12-03 (owner, negate timing): an opponent's On Summon effect is answered twice: first a negate-only window
	# before it resolves (`negates`; only "Negate the activation"), then the regular window after it (only "Destroy
	# that card", where it was before; nothing is left to negate). Every other activation: one window, both options.
	# O11 (owner feedback 2026-12-07: "it picked destroy by itself"): the regular window after an On Summon effect only
	# had "Destroy that card", so it was taken without asking. Now a negating Trap answers an On Summon effect once,
	# in the negate window (after the summoner chose to use the effect, O4), with both choices; it is not offered
	# again after the effect (EffectEngine._trap_eligible). Every other activation: one window, both choices.
	# When only one choice can happen (the activated card already left the Field) it is taken without asking (the
	# 2026-12-02 rule for every "Choose one").
	t[140] = {"flags": ["exhaust_on_spent"], "trap": {"when": "activate", "negates": true,
		"ops": [{"op": "mode", "prompt": "Choose one.", "options": [
			{"label": "Negate the activation", "ops": [{"op": "negate"}]},
			{"label": "Destroy that card", "cond": {"event_card_destroyable": true}, "ops": [{"op": "destroy", "target": "event.card"}]}]}]}}
	# Owner feedback 2026-10-18: only when a Power's effect is activated, not when it is played.
	t[153] = {"trap": {"when": "activate", "power_only": true, "effect_only": true, "ops": [{"op": "destroy", "target": "event.card"}, hp("opp", -4)]}}
	t[163] = {"trap": {"when": ["activate", "attack"], "ops": [ch({"kind": "field_card", "side": "self", "not_self": true}, "u", false, "Destroy any number of your cards (+10 HP each)."),
		{"op": "plan_b"}]}}
	t[163]["trap"]["ops"][0]["n"] = "any"
	# User decision 2026-10-15: Plan B must destroy at least one card, and is only offered
	# when you control another card to destroy.
	t[163]["trap"]["ops"][0]["min"] = 1
	t[163]["trap"]["needs_target"] = true
	# 2026-11-17 (design/card-database-update-2026-11-17.md): an attack on a unit in this column: Curse and Debilitate on the attacked unit, +8/+8 this turn.
	# Venom Injection, 2026-11-24: Paralyse (was Curse).
	t[164] = {"trap": {"when": "attack", "target_column": true, "ops": [st("event.target", "paralyse"), st("event.target", "debilitate"),
		{"op": "stat", "target": "event.target", "atk": 8, "def": 8, "until": "turn"}]}}
	# Hero Appears, 2026-11-24: "If your opponent Summons a Unit with 20 ATK or more" (was a 2 Cost or higher Unit).
	t[52] = {"trap": {"when": "summon", "cond": {"event_atk_min": 20}, "ops": [ch({"kind": "spent", "side": "self", "unit_card": true, "cost_max": 2}, "u", false, "Summon a 2-cost or lower unit from your Spent."),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "atk"}]}}
	t[165] = {"trap": {"when": "summon", "cond": {"event_atk_min": 20}, "ops": [ch({"kind": "spent", "side": "self", "unit_card": true, "atk_max": 20}, "u", false, "Summon a unit with 20 ATK or less from your Spent."),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "atk"}]}}
	# Do Not Open Box (2026-11-03): "If your opponent Destroys this Trap: Summon a Unit from Draw in this
	# Column." It answers its own destruction while set (`self_destroyed`), by an opponent's effect, through
	# the ordinary Trap window. The column is the zone it was set in (the window event carries it).
	# 2026-12-09 sheet: "If your opponent Reveals or Destroys this Trap" (`st_revealed`, EffectOps._queue_revealed).
	t[191] = {"trap": {"when": ["st_destroyed", "st_revealed"], "self_destroyed": true, "self_revealed": true, "by_opponent": true,
		"ops": [ch({"kind": "spent_or_draw", "side": "self", "unit_card": true}, "u", false, "Summon a unit from your Draw or Spent into this column."),
			need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}]}}
	# Mithral Dome (2026-11-18: a Trap, was a Power): "If an Effect is activated that Destroys a Spell/Trap/Power:
	# Destroy this card instead." Answers an opponent's effect about to destroy its controller's Spells, Traps or
	# Powers (EffectOps._dome_window); all of them survive that effect and the Dome is destroyed instead.
	t[192] = {"trap": {"when": "st_would_destroy", "ops": [{"op": "dome_shield"}]}}
	# Counter Transmutation (2026-10-18): when any Spell/Trap is destroyed (either side), its owner puts
	# a Power from their own Spent into a free Power zone without paying its cost.
	# 2026-12-03 sheet: "If your Spell or Trap is Destroyed" (`own_only`: its controller's only).
	# 2026-12-09 sheet: "If your Spell or Trap is Revealed or Destroyed" (`st_revealed` too).
	t[184] = {"trap": {"when": ["st_destroyed", "st_revealed"], "own_only": true, "cond": {"free_power_zone": true},
		"ops": [ch({"kind": "spent", "side": "self", "category": ["power"], "playable": true}, "u", false, "Activate a Power from your Spent."),
			need("u"), {"op": "put_power", "target": "$u"}]}}

	# ------------------------------------------------------------ Powers
	t[88] = {"flags": ["elemental_mastery"]}   # +6 per copy on top of the base +6 (BattleOps.type_bonus)
	t[53] = {"aura": [{"to": "own_units", "filter": {"basic": true}, "atk": 8}]}
	t[54] = {"aura": [{"to": "own_units", "atk": {"unique_races": "self", "mul": 2}}]}   # 2026-11-24: ATK only
	# 2026-12-07c sheet (K2): costs 2 AP to play (was 1) and its once-per-turn Fusion Summon no longer loses 1 AP.
	t[89] = {"abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	# 2026-12-09 sheet: "take -2 HP Damage to choose one: apply Reveal to a Spell or Trap; apply 1 Infiltrate to your Unit."
	t[55] = {"abilities": [abil("Take 2 Damage: Reveal a Spell or Trap, or Infiltrate your unit", [{"op": "mode", "options": [
		{"label": "Reveal a Spell or Trap", "ops": [ch({"kind": "facedown"}, "u", false, "Reveal a Spell or Trap."), rv("$u")]},
		{"label": "Apply 1 Infiltrate to your unit", "ops": [ch({"kind": "unit", "side": "self"}, "v", false, "Apply 1 Infiltrate to your unit."), st("$v", "infiltrate")]}]}], true, {"hp": 2})]}
	# 2026-11-18: the once-per-turn Paralyse costs taking 2 HP Damage.
	t[90] = {"abilities": [abil("Take 2 Damage: apply 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "paralyse")], true, {"hp": 2})]}
	# 2026-12-03 sheet: "Once per turn: You can apply 1 Rune to a Unit" (was asked at the start of your turn).
	# 2026-12-07c sheet (K1): back to "Start of turn: You can apply 1 Rune to a Unit": asked at the start of its
	# controller's turn (optional), no longer an on-card ability.
	t[91] = {"on": [trig("start_turn", [ch({"kind": "unit"}, "u", true, "Apply 1 Rune to a unit?"), st("$u", "rune")], "own_turn", "start of turn")]}
	t[92] = {"abilities": [abil("Apply 1 Retain to a card in your Hand", [ch({"kind": "hand", "side": "self"}, "h"), st("$h", "retain")])]}
	t[137] = {"flags": ["hand_fusion"]}
	t[148] = {"abilities": [abil("Exhaust a unit you control: destroy a unit", [ch({"kind": "unit", "side": "self"}, "x", false, "Exhaust a unit you control."),
		{"op": "move", "target": "$x", "to": "exhaust"}, ch({"kind": "unit"}, "u", false, "Destroy a unit."), {"op": "destroy", "target": "$u"}])]}
	# Mark of Desire. 2026-12-10 sheet: no activation condition (was "only if your Deck does not contain a 0 Cost card");
	# Ongoing "Your Base AP increases by +1 AP. You cannot play 0 Cost cards." (`no_zero_cost_plays`,
	# GameCore.effect_block_reason: its controller cannot summon, cast, set or play a card whose current cost is 0).
	t[149] = {"flags": ["abyss_ap", "no_zero_cost_plays"]}
	t[139] = {"flags": ["spells_cost_less"]}
	t[166] = {"flags": ["traps_cost_less"]}
	t[167] = {"abilities": [abil("Heal 4 HP or your opponent takes 4 Damage", [{"op": "mode", "options": [
		{"label": "Heal 4 HP", "ops": [hp("self", 4)]}, {"label": "Opponent takes 4 Damage", "ops": [hp("opp", -4)]}]}])]}
	# 2026-10-18: draw first, then discard (Hand to Spent).
	t[168] = {"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."),
		{"op": "move", "target": "$h", "to": "spent"}])]}
	# 2026-12-07 sheet: 168 and 169 swapped names. 168 is now Options (disabled; the text above is unchanged) and 169
	# is Tactical Arrangements: once per turn, draw a card, then you can discard a card (was Options' start-of-turn draw).
	t[169] = {"abilities": [abil("Draw a card, then you can discard a card", [{"op": "draw", "n": 1},
		ch({"kind": "hand", "side": "self"}, "h", true, "Discard a card? Send it from Hand to Spent."), need("h"),
		{"op": "move", "target": "$h", "to": "spent"}])]}
	# -1 AP since 2026-11-03 (GameCore.current_cost). 2026-12-03 sheet: "If you have no Units: your Units in Hand cost
	# -1 AP" (whatever the opponent has).
	t[178] = {"flags": ["units_cost_less_if_behind"]}
	# 2026-11-10: now a Spell (was a Power): Burn to a unit, which gains +4 ATK and is Fire Type this turn.
	# 2026-11-18: 4 Burn (was 1).
	t[179] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 4 Burn to a unit; it gains +4 ATK and is Fire Type this turn."),
		st("$u", "burn", 4), {"op": "stat", "target": "$u", "atk": 4, "until": "turn"}, {"op": "type_turn", "target": "$u", "type": "Fire"},
		# FB-15 (2026-12-03b): records whose Lantern affects the unit this turn (Edwin 16 / Solomon 37 Transform).
		{"op": "lantern_mark", "target": "$u"}]}
	t[44] = {"flags": ["no_set"]}
	# Muscle of the Marked Claw (new 2026-11-17). 2026-12-03 sheet: once per turn it switches the ATK/DEF of one of the
	# opponent's Unprotected Units in this Column until the end of this turn (SpecialOps._op_swap_unit; was: change
	# its Stance).
	# 2026-12-08 sheet: the switch is gone. Ongoing "If this Unit's Attack does not Destroy the Attacked Unit: this Unit gains
	# +4 ATK": after each battle it fights as the attacker against a unit that is still on the Field (BattleOps._op_battle,
	# "attack_not_destroyed"). Each gain stacks; no duration is stated, so it lasts while Muscle is on the Field.
	# 2026-12-09 sheet: On Summon and at the start of your turn 1 Blind and 1 Infiltrate (was Blind only).
	t[198] = {"on": [trig("summoned", [st("self", "blind"), st("self", "infiltrate")]),
		trig("start_turn", [st("self", "blind"), st("self", "infiltrate")], "own_turn", "start of turn"),
		trig("attack_not_destroyed", [{"op": "stat", "target": "self", "atk": 4}], "self", "its attack did not destroy the attacked unit")]}
	# Heretic of the Divine Order (new 2026-11-17). 2026-11-18: Heretic of Divine Pantheon, a transformation-only
	# 3-cost God (from Soul of Just Balance, 204): no On Summon; cannot be Tributed or Sacrificed.
	# 2026-11-24: once per turn take 8 HP Damage, then either Destroy a Power or apply Retain to a card in your Hand,
	# which permanently costs 1 AP less (its old any Buff / any Debuff abilities went to Rotmaw Risen, 60).
	# 2026-12-08 sheet: the Retain no longer makes that card permanently cost 1 AP less.
	t[201] = {"flags": ["no_tribute"],
		"abilities": [abil("Take 8 Damage: destroy a Power, or Retain a card in Hand", [{"op": "mode", "options": [
			{"label": "Destroy a Power", "ops": [ch({"kind": "power"}, "u", false, "Destroy a Power."), {"op": "destroy", "target": "$u"}]},
			{"label": "Apply 1 Retain to a card in Hand", "ops": [
				ch({"kind": "hand", "side": "self"}, "h", false, "Apply 1 Retain to a card in your Hand."),
				st("$h", "retain")]}]}], true, {"hp": 8})]}
	# Soul of Burning Revenge (new 2026-11-17, a Spirit Unit) -> Zadus The Disavowed (203) at 16 Burn.
	t[202] = {"on": [trig("summoned", soul_summon("Fire"))],
		"abilities": [transform_abil({"self_status_min": {"s": "burn", "n": 16}})]}
	# 2026-11-18: Zadus On Summon: the opponent takes 10, then you Heal 10; once per turn 1 Cleanse to a unit; On
	# Destruction you take 10; cannot be Tributed or Sacrificed.
	t[203] = {"flags": ["no_tribute"], "on": [trig("summoned", [hp("opp", -10), hp("self", 10)]), trig("destroyed", [hp("self", -10)])],
		"abilities": [abil("Apply 1 Cleanse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "cleanse")])]}
	# The 18 Nov 2026 Souls (Spirit Units, 2 Spirit): each On Summon gives its controller's Adjacent units of its Type
	# 1 Eternal and 1 Cleanse (as 160 / 202) and Transforms into a God (owner rulings of the 18 Nov batch).
	# Soul of Thundering Storm -> Shen (21): both players' Exhaust piles together hold 5 or more cards.
	t[209] = {"on": [trig("summoned", soul_summon("Lightning"))],
		"abilities": [transform_abil({"num": {"pile": "exhaust", "who": "both"}, "min": 5})]}
	# Soul of Just Balance -> Heretic of Divine Pantheon (201): "You can lose 2 AP to Transform" (a cost; needs 2 AP).
	t[204] = {"on": [trig("summoned", soul_summon("Physical"))],
		"abilities": [transform_abil({}, [], [{"op": "ap", "n": -3}], {"ap": 3})]}   # 2026-12-09 sheet: lose -3 AP (was 2)
	# Soul of Malevolent Destruction -> Zorath (22). 2026-12-03 sheet: "If your opponent has at least 30 HP more than
	# you: you can Transform this Unit" (was: apply 1 Paralyse to it and Exhaust an Adjacent Dark Unit to Transform).
	t[205] = {"on": [trig("summoned", soul_summon("Dark"))],
		"abilities": [transform_abil({"opp_hp_more_by": 30})]}
	# Soul of Pure Creation -> Auric (23): if you control Auric's Disciple (207), take 8 HP Damage to Transform,
	# then Exhaust that Auric's Disciple. 2026-12-03 sheet: "take -8 HP Damage and Exhaust 'Auric's Disciple' to
	# Transform": both are the cost, paid before it transforms.
	t[206] = {"on": [trig("summoned", soul_summon("Light"))],
		"abilities": [transform_abil({"count": {"kind": "unit", "side": "self", "card_id": 207}, "min": 1}, [],
			[{"op": "choose", "sel": {"kind": "unit", "side": "self", "card_id": 207}, "as": "x", "optional": false,
				"cancellable": true, "prompt": "Choose the Auric's Disciple to Exhaust (you take 8 Damage to Transform)."},
			hp("self", -8), {"op": "move", "target": "$x", "to": "exhaust"}], {"hp": 8})]}
	# Soul of Benevolent Protection -> Neva (161): your opponent controls at least 3 more Units than you.
	t[208] = {"on": [trig("summoned", soul_summon("Earth"))],
		"abilities": [transform_abil({"opp_units_more_by": 3})]}
	# Auric's Disciple (new 2026-11-18).
	t[207] = {"abilities": [abil("Apply 4 Medic to this unit", [st("self", "medic", 4)])]}

	# ------------------------------------------------------------ Fusion
	# 2026-11-03: "Unit with 20 or more ATK or DEF" (stat_min) is a material whose current ATK or
	# current DEF is 20 or more (FusionOps._mat_stats, as Razeon's old "20 ATK or more").
	# 2026-11-24: On Summon you can apply Reveal to your opponent's set Spells/Traps (was every one, mandatory); On
	# Destruction you can Destroy a Power (was 1 Paralyse to every unit).
	# 2026-12-03 sheet: "Apply Reveal to your opponent's Spells and Traps" is mandatory again (no "You can").
	t[56] = {"fusion": [{"stat_min": 20}, {"type": "Lightning"}], "on": [trig("summoned", [all_({"kind": "facedown", "side": "opp"}), rv("$all")]),
		# 2026-12-09 sheet: On Leave "If this Unit is Destroyed: you must apply Reveal to your Spells and Traps." (was: you
		# can Destroy a Power).
		trig("destroyed", [all_({"kind": "facedown", "side": "self"}), rv("$all")])]}
	# 2026-11-03: the On Summon is gone; a second once-per-turn ability targets one unit.
	# 2026-12-08 sheet: "You can change the Stance of your opponent's Unprotected Units." moved to On Summon (optional,
	# asked only while there is one); once per turn only the Infiltrate and Nimble remain.
	t[57] = {"fusion": [{"stat_min": 20}, {"type": "Earth"}],
		"on": [trig("summoned", [{"op": "confirm", "prompt": "Change the Stance of your opponent's unprotected units?",
				"cond": {"count": {"kind": "unit", "side": "opp", "unprotected": true}, "min": 1}},
			all_({"kind": "unit", "side": "opp", "unprotected": true}), {"op": "stance", "target": "$all"}])],
		"abilities": [abil("Apply 1 Infiltrate and 1 Nimble to a unit", [ch({"kind": "unit"}, "u"), st("$u", "infiltrate"), st("$u", "nimble")])]}
	# 2026-11-03: discard (Hand to Spent) first, then draw. 2026-12-03 sheet: draw a card, then discard a card.
	t[58] = {"fusion": [{"stat_min": 20}, {"type": "Fire"}], "on": [trig("summoned", [ch({"kind": "power"}, "u", true, "Destroy a Power?"), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."),
			{"op": "move", "target": "$h", "to": "spent"}])]}
	t[59] = {"fusion": [{"race": "Mage"}, {"type": "Water"}], "on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true}, "u", true, "Destroy a Spell or Trap?"), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Apply 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "paralyse")]), abil("Apply 1 Infiltrate to a unit", [ch({"kind": "unit"}, "u"), st("$u", "infiltrate")])]}
	# 2026-11-24: no On Summon; once per turn 1 of any Buff to a Unit and once per turn 1 of any Debuff to a Unit (the
	# Heretic's old abilities, 201).
	t[60] = {"fusion": [{"has_debuff": true}, {"has_buff": true}],
		"abilities": [abil("Apply 1 of any Buff to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": ANY_BUFF}]),
			abil("Apply 1 of any Debuff to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": ANY_DEBUFF}])]}
	# 2026-11-03: On Summon an optional 8 Medic on an adjacent unit (its controller's own, as every
	# "Adjacent" card); the ability discards a unit card from Hand (to Spent) for +1 AP.
	t[61] = {"fusion": [{"stat_min": 20}, {"type": "Light"}], "on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 8 Medic to an adjacent unit?"), st("$u", "medic", 8)])],
		"abilities": [abil("Discard a unit to gain +1 AP", [ch({"kind": "hand", "side": "self", "unit_card": true}, "h", false, "Discard a unit (Hand to Spent) to gain 1 AP."),
			{"op": "move", "target": "$h", "to": "spent"}, {"op": "ap", "n": 1}])]}
	t[93] = {"fusion": [{"stat_min": 20}, {"type": "Physical"}], "on": [trig("summoned", [st("self", "eternal")])]}
	# 2026-11-24: its Debilitate ability and its On Destruction are gone.
	t[94] = {"fusion": [{"has_type": true}, {"same_type_as": 0}], "on": [trig("summoned", [{"op": "mirrorflesh"}])]}
	# 2026-11-24 (owner): materials "2 Units that are either Dark, Light or Physical" (was Dark Unit + Light Unit).
	t[141] = {"fusion": [{"type_in": ["Dark", "Light", "Physical"]}, {"type_in": ["Dark", "Light", "Physical"]}], "flags": ["type_summon_lock"],
		"abilities": [abil("Change Type (Physical/Light/Dark)", [{"op": "declare_type", "types": ["Physical", "Light", "Dark"], "as": "ty"}, {"op": "set_type", "target": "self", "var": "ty"}])],
		"on": [trig("destroyed", [ch({"kind": "unit", "type": "$snap_type"}, "u", true, "Make a unit with the same Type lose 12 ATK/DEF?"), {"op": "stat", "target": "$u", "atk": -12, "def": -12}])]}
	t[142] = {"fusion": [{"race": "Dragon"}, {"type": "Lightning"}], "on": [trig("summoned", [st("self", "pierce")]),
		trig("start_turn", [{"op": "stat", "target": "self", "atk": 6, "def": -6}], "own_turn", "start of turn")]}   # 2026-11-24: permanently +6 / -6
	# 2026-11-03: On Summon 2 Blind to the opponent's units; the second ability is Freaky Funday's
	# switch (ATK/DEF of every unit now on the Field, and in card effects, until end of turn).
	t[143] = {"fusion": [{"stat_min": 20}, {"type": "Water"}], "on": [trig("summoned", [all_({"kind": "unit", "side": "opp"}), st("$all", "blind", 2)])],
		"abilities": [abil("Apply 1 Nimble to all your units", [all_({"kind": "unit", "side": "self"}), st("$all", "nimble")]),
			abil("Switch ATK/DEF of your units until end of turn", [{"op": "swap_all", "side": "self"}])]}
	# Stone Guardian (2026-11-24): once per turn add an Earth Unit from Spent or Draw to Hand; On Destruction you can apply
	# 1 Cleanse to a Unit. The On Summon Cleanse and the Lightning battle immunity are gone.
	# 2026-12-09 batch 4 sheet: DEF 18 (data); the search is "from Draw to Hand" only (was Draw or Spent).
	t[144] = {"fusion": [{"race": "Warrior"}, {"type": "Earth"}],
		"abilities": [abil("Add an Earth unit from Draw to Hand", [ch({"kind": "draw", "side": "self", "type": "Earth", "unit_card": true}, "c", false, "Add an Earth unit from Draw to Hand."),
			{"op": "move", "target": "$c", "to": "hand"}])],
		"on": [trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 Cleanse to a unit?"), st("$u", "cleanse")])]}
	# 2026-12-09 sheet: On Summon "You must apply 8 Burn to your Units." (was 10 Burn to all Units); once per turn "You can
	# apply 6 Burn to your Units to Heal +10 HP." (was: lose 1 AP). The Burn is the price: the Heal follows even if a
	# Cleanse prevents some of it.
	t[145] = {"fusion": [{"race": "Mage"}, {"type": "Fire"}], "on": [trig("summoned", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 8)])],
		"abilities": [abil("Apply 6 Burn to your units: Heal 10 HP", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 6), hp("self", 10)])]}
	# Akiramari (2026-11-03): three Basic Unit materials. On Summon an optional search of any card
	# from Draw that costs 1 AP less this turn (as the Tag Teams). Once per turn a Basic Unit from
	# Draw into a free zone of yours adjacent to it ("beside"). +8 ATK/DEF per adjacent Basic Unit
	# of yours. The On Destroy summon is unchanged; the 5 Medic On Summon is gone.
	# 2026-11-24 (owner): materials "3 Basic Units with the same Type"; On Summon its Type becomes the Tributes' Type
	# (SpecialOps._op_type_from_mats) before the optional search.
	# 2026-12-03 sheet: the On Summon search is gone; only the Type change remains.
	# 2026-12-07c sheet (K5): the Ongoing +8 ATK/DEF per adjacent Basic Unit is gone. Once per turn it has two separate
	# abilities, each once per turn (lead's default): the Basic Unit summon, and "You can Destroy an Adjacent Basic
	# Unit to make this Unit gain +4 ATK/DEF" (one of your own, adjacency is a side's own zones; the 2026-12-08 sheet says
	# so: "one of your Adjacent Basic Units"). No duration is
	# stated, so the +4/+4 lasts while Akiramari stays on the Field; it is only gained if that unit was Destroyed.
	t[146] = {"fusion": [{"category": ["basic_unit"], "has_type": true}, {"category": ["basic_unit"], "same_type_as": 0}, {"category": ["basic_unit"], "same_type_as": 0}],
		"on": [trig("summoned", [{"op": "type_from_mats"}]),
			trig("destroyed", [ch({"kind": "spent_or_draw", "side": "self", "basic": true}, "u", true, "Summon a Basic Unit from Spent or Draw to this zone?"), need("u"), {"op": "summon", "target": "$u", "place": "orig", "stance": "choose"}])],
		"abilities": [abil("Summon a Basic Unit from Draw to an adjacent zone", [ch({"kind": "draw", "side": "self", "basic": true}, "u", false, "Summon a Basic Unit from Draw to a zone adjacent to Akiramari."),
			{"op": "summon", "target": "$u", "place": "beside", "stance": "choose"}]),
			abil("Destroy an adjacent Basic Unit: +4 ATK/DEF", [ch({"kind": "unit", "side": "self", "adjacent": true, "basic": true}, "u", false, "Destroy an adjacent Basic Unit."),
				{"op": "destroy", "target": "$u"}, {"op": "require", "cond": {"var_off_field": "u"}}, {"op": "stat", "target": "self", "atk": 4, "def": 4}])]}
	# Demented Apparition (2026-11-03 ruling): an opponent's unit that can attack it cannot attack
	# other units ("taunt", BattleOps.attack_targets); direct attacks are not restricted.
	t[147] = {"fusion": [{"stat_min": 20}, {"type": "Dark"}], "flags": ["taunt"],
		# 2026-11-24: On Summon 4 Poison and 1 Debilitate to each of your opponent's units (was 2 Paralyse to the
		# unprotected ones); On Destruction you can change the Stance of your opponent's units (was every unit, mandatory).
		"on": [trig("summoned", [all_({"kind": "unit", "side": "opp"}), st("$all", "poison", 4), st("$all", "debilitate")]),
			trig("start_turn", [all_({"kind": "unit", "side": "opp"}), {"op": "stat", "target": "$all", "def": -8}], "own_turn", "start of turn"),
			trig("destroyed", [{"op": "confirm", "prompt": "Change the Stance of your opponent's units?", "cond": {"count": {"kind": "unit", "side": "opp"}, "min": 1}},
				all_({"kind": "unit", "side": "opp"}), {"op": "stance", "target": "$all"}])]}
	# 2026-11-10: a 3-cost Unit, transformation-only (Solomon, the Captain). Once per turn, while Protected by a
	# unit (one in front of it), destroy that unit for 1 Eternal and +1 AP. On Destruction: take 10.
	# 2026-11-18: On Summon +1 AP (was 2 Pierce); once per turn, while it is Protecting a Unit (the unit behind it),
	# Exhaust that unit for 1 Eternal and a permanent +4 ATK (was: destroy its protector for Eternal + 1 AP); On
	# Destruction 8 Burn to each of your units (was: take 10).
	# 2026-11-24 (owner): once per turn Exhaust one of YOUR units in this Column (not itself) for 1 Eternal and a
	# permanent +6 ATK (it no longer needs to be Protecting); On Destruction 12 Burn to each of your units (was 8).
	t[181] = {"on": [trig("summoned", [{"op": "ap", "n": 1}]), trig("destroyed", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 12)])],
		# 2026-12-03 (owner): "permanently gains +6 ATK" is for the rest of this Duel (`until` "game"): it survives
		# Solomon leaving the Field.
		# 2026-12-07c sheet (K4): "to make this Unit permanently gain +4 ATK": +4 (was +6) and no Eternal any more.
		# 2026-12-08 sheet: ATK 26; "Exhaust one of your Adjacent Units to make this Unit gain +4 ATK" (was a unit in this
		# Column, "permanently"). No duration is stated, so the gain lasts while Solomon is on the Field (owner, 3 Dec).
		"abilities": [abil("Exhaust an adjacent unit: +4 ATK", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", false, "Exhaust one of your adjacent units."),
			{"op": "move", "target": "$u", "to": "exhaust"}, {"op": "stat", "target": "self", "atk": 4}])]}
	# Ultimate Dragon (2026-11-03): ?/?, the combined ATK/DEF of the units Tributed for its Fusion
	# Summon (as Mirrorflesh 94; its Type stays none).
	t[151] = {"fusion": [{"race": "Dragon"}, {"race": "Dragon"}, {"race": "Dragon"}], "abilities": [abil("Apply 10 Burn, 4 Poison or 1 Curse to a unit", [ch({"kind": "unit"}, "u"),
		{"op": "mode", "options": [{"label": "10 Burn", "ops": [st("$u", "burn", 10)]}, {"label": "4 Poison", "ops": [st("$u", "poison", 4)]}, {"label": "1 Curse", "ops": [st("$u", "curse")]}]}])],
		"on": [trig("summoned", [{"op": "mirrorflesh", "keep_type": true}]),
			trig("destroyed", [yes("Double all Debuffs on the Field?"), {"op": "double_debuffs", "side": "any"}])]}
	# Necro, the Loathsome (2026-10-18). On Summon it takes a copy of every Debuff on the other units
	# (a copied Debilitate suppresses its own effects too). The ability doubles its Debuffs, then
	# applies those doubled stacks to a chosen opponent's unit.
	# 2026-11-03 materials: Monster Unit + Dark Unit.
	# 2026-11-18: the doubled Debuffs go to any unit (was an opponent's).
	t[188] = {"fusion": [{"race": "Monster"}, {"type": "Dark"}], "on": [trig("summoned", [{"op": "copy_all_debuffs"}])],
		"abilities": [abil("Double this unit's Debuffs and give them to a unit", [ch({"kind": "unit"}, "u", false, "Choose a unit to receive this unit's doubled Debuffs."),
			{"op": "spread_debuffs", "target": "$u"}])]}
	t[188]["abilities"][0]["cond"] = {"self_has_debuff": true}
	# Owlbear Druid (new 2026-11-03). The Race change is one-shot, like Chaos Witch's (13) Type change:
	# this unit, then every unit of its controller, take the declared Race (any Race of the card pool)
	# and keep it until changed again. While it is on the Field, the opponent's units with its current
	# Race cannot attack (BattleOps._cannot_attack_reason).
	t[189] = {"fusion": [{"race": "Beast"}, {"type": "Physical"}], "flags": ["same_race_no_attack"],
		"abilities": [abil("Change this unit's Race: all your units become it", [{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."},
			{"op": "set_race", "target": "self", "var": "race"}, all_({"kind": "unit", "side": "self", "not_self": true}), {"op": "set_race", "target": "$all", "var": "race"}])]}
	# Snow Tiger Paladin (new 2026-11-03). 2026-11-10: both effects are continuous (were checked at turn
	# start): while it is Protecting a Unit (a unit behind it) its controller's Traps cost 1 AP less, and
	# while it is Protected by a Unit (a unit in front of it) their Traps cannot be Destroyed
	# (GameCore.snow_tiger_active).
	t[190] = {"fusion": [{"race": "Beast"}, {"type": "Light"}], "flags": ["snow_tiger"],
		# 2026-11-24: the unit summoned then gets 1 Paralyse and 1 Debilitate.
		"on": [trig("summoned", [ch({"kind": "draw", "side": "self", "unit_card": true, "cost_max": 2}, "u", true, "Summon a 2-cost or lower unit from Draw into this column? It gets 1 Paralyse and 1 Debilitate."),
				need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}, st("$u", "paralyse"), st("$u", "debilitate")])]}

	# ------------------------------------------------------------ Arcane
	# 2026-11-24: On Summon 8 Burn to a unit you control (chosen; itself included); On Destruction 8 Burn (was 4).
	t[98] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self"}, "u", false, "Apply 8 Burn to a unit you control."), st("$u", "burn", 8)]), trig("destroyed", [by_unit_st("burn", 8)])],
		"abilities": [abil("Reveal a Spell or Trap", [ch({"kind": "facedown"}, "u"), rv("$u")])]}
	# 2026-12-09 sheet: On Summon 1 Curse and 5 Poison on itself (was Curse only).
	t[62] = {"on": [trig("summoned", [st("self", "curse"), st("self", "poison", 5)]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 Curse to a unit?"), st("$u", "curse")])],
		"abilities": [abil("Apply 1 Debilitate to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "debilitate")])]}
	# The Last Foundation (2026-11-03): the Reveal is optional (asked only while a Spell/Trap is on
	# the Field); a once-per-turn Freaky Funday switch; On Destroy its controller exhausts a card of
	# their own choice from their own Spent (mandatory while it holds another card).
	# 2026-12-03 sheet: the Eternal comes at the start of your turn (was the end of your turn).
	t[63] = {"on": [trig("summoned", [{"op": "confirm", "prompt": "Reveal all Spells and Traps?", "cond": {"count": {"kind": "backrow", "spell_trap": true}, "min": 1}},
			all_({"kind": "backrow", "spell_trap": true}), rv("$all")]),
		trig("start_turn", [st("self", "eternal")], "own_turn", "start of turn"),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "not_self": true}, "u", false, "Exhaust a card from your Spent."), {"op": "move", "target": "$u", "to": "exhaust"}])],
		"abilities": [abil("Switch ATK/DEF of all units until end of turn", [{"op": "swap_all"}])]}
	# 2026-11-18: +2 ATK/DEF per card in your Exhaust (was +4); the On Destruction is gone; "If this Unit is
	# Sacrificed or Tributed: you can move a card from Exhaust to Draw" (as Bronze Salaman 186).
	# 2026-12-03 sheet: per card in BOTH players' Exhaust (was its controller's).
	t[64] = {"aura": [{"to": "self", "atk": {"pile": "exhaust", "who": "both", "mul": 2}, "def": {"pile": "exhaust", "who": "both", "mul": 2}}],
		"on": [trig("tribute_or_sacrifice", [ch({"kind": "exhaust", "side": "self"}, "u", true, "Move a card from Exhaust to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	t[66] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Shield to an adjacent unit?"), st("$u", "eternal")])],
		"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."), {"op": "move", "target": "$h", "to": "spent"}])]}
	t[95] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "opp", "unprotected": true, "column": true}, "u", false, "Choose an opponent's unprotected unit in this column."),
		need("u"), st("$u", "paralyse", 2), {"op": "copy_stats", "from": "$u", "type": true, "race": true, "art": true}]),
		# 2026-11-24: On Destruction you can change the Race and the Type of a Unit (each chosen; was: double the Debuffs).
		trig("destroyed", [ch({"kind": "unit"}, "u", true, "Change the Race and Type of a unit?"), need("u"),
			{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."}, {"op": "set_race", "target": "$u", "var": "race"},
			{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"}, {"op": "set_type", "target": "$u", "var": "ty"}])]}
	# The Creeping Null (2026-11-03): an optional Rune On Summon; On Destroy its controller destroys a
	# unit with at least 1 Rune, either side (mandatory while one exists).
	# Null, Familiar to Roma (2026-11-24): no On Summon; once per turn you can apply 1 Rune to a Unit (was Debilitate).
	t[65] = {"on": [trig("destroyed", [ch({"kind": "unit", "has_status": "rune"}, "u", false, "Destroy a unit with a Rune."), {"op": "destroy", "target": "$u"}])],
		# 2026-12-09 sheet: "You can apply 1 Rune and 1 Paralyse to a Unit."
		"abilities": [abil("Apply 1 Rune and 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "rune"), st("$u", "paralyse")])]}
	t[97] = {"on": [trig("summoned", [st("self", "cleanse", 3), st("self", "infiltrate", 3)]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 2 Rune to a unit?"), st("$u", "rune", 2)])],
		"aura": [{"to": "self", "atk": 20, "cond": {"hp_lower": true}}]}
	# Yamata (2026-11-03): the start-of-turn 6 Damage became a once-per-turn Poison in its column. 2026-11-10:
	# 8 Eternal and 8 Nimble on Summon; 4 Poison; On Destruction the OPPONENT may take a Power (0 AP this turn).
	t[183] = {"on": [trig("summoned", [st("self", "eternal", 8), st("self", "nimble", 8)]),
		trig("destroyed", [ch({"kind": "spent_or_draw", "side": "opp"}, "u", true, "Add a card from your Draw or Spent to Hand? It costs 0 AP this turn.", "opp"),
			need("u"), {"op": "move", "target": "$u", "to": "hand"}, {"op": "cost_turn", "target": "$u", "zero": true}])],
		"abilities": [abil("Apply 4 Poison to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "poison", 4)])]}
	# 2026-11-18: Base ATK/DEF become +10 per Rune used for its Summon (SpecialOps._op_roma sets the base); the
	# ability's cost is 1 Paralyse on this unit (was 10 HP), applied after the target is chosen.
	# 2026-11-24: +8 per Rune (was 10); the ability's cost is 1 Paralyse and 1 Rune on this unit.
	# 2026-12-03 sheet: a 0/0 Unit whose Ongoing "This Unit gains +8 ATK/DEF for each Rune used for its Summon" is a
	# continuous gain (an aura on itself; was: its Base ATK/DEF became 8 per Rune On Summon). Debilitate suppresses
	# it; the count is kept while it stays on the Field (SummonOps._op_tribute `runes_used`).
	var roma_gain := {"runes_used": "self", "mul": 8}
	t[96] = {"aura": [{"to": "self", "atk": roma_gain, "def": roma_gain}],
		"abilities": [abil("Paralyse and Rune this unit: destroy a unit with lower ATK", [ch({"kind": "unit", "atk_below_self": true}, "u"), st("self", "paralyse"), st("self", "rune"), {"op": "destroy", "target": "$u"}])]}
	# Bronze Salaman (2026-10-18): an optional Fusion Summon from the Field as it lands; when it is
	# sacrificed or tributed (undebilitated), an optional Retain on a card in your Hand.
	t[186] = {"on": [trig("summoned", [{"op": "fusion_possible", "sources": ["field"]}, yes("Fusion Summon using units you control?"), {"op": "fusion", "sources": ["field"]}]),
		trig("tribute_or_sacrifice", [ch({"kind": "hand", "side": "self"}, "h", true, "Apply 1 Retain to a card in your Hand?"), st("$h", "retain")])]}

	# ------------------------------------------------------------ Spirit
	# Grandmother Kaya (2026-11-03): only while the opponent has more cards on the Field than you.
	t[170] = {"on": [trig("summoned", [{"op": "if", "cond": {"opp_units_at_least_mine": true}, "then": [ch({"kind": "hand", "side": "self"}, "h", true, "Discard a card (Hand to Spent) to gain 1 AP?"),
			need("h"), {"op": "move", "target": "$h", "to": "spent"}, {"op": "ap", "n": 1}]}]),
		trig("destroyed", [{"op": "require", "cond": {"count": {"kind": "spent", "side": "self", "not_self": true}, "min": 1}},
			yes("Take 6 Damage to add a card from Spent to Hand?"), hp("self", -6), ch({"kind": "spent", "side": "self", "not_self": true}, "u", false, "Add a card from Spent to Hand."), {"op": "move", "target": "$u", "to": "hand"}])]}
	t[170]["on"][0]["filter"] = {"opp_units_at_least_mine": true}   # no trigger at all while the condition fails
	# 2026-11-18: Kaya's On Destruction costs 6 HP Damage (was 10). Its, Flying Sandworm's and Cliff's "You must
	# Exhaust this Unit" lines are gone: every Spirit is Exhausted when it leaves the Field.
	t[171] = {"flags": ["direct_attack"], "on": [trig("start_turn", [{"op": "stat", "target": "self", "atk": 6}], "own_turn", "start of turn")]}
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Tyde is an Arcane Unit: On Summon a card in your Hand permanently costs 1 AP less.
	# 2026-12-03 sheet: "You can make a card in Hand cost -1 AP until the end of this turn" (was permanently).
	t[172] = {"on": [trig("summoned", [ch({"kind": "hand", "side": "self"}, "c", true, "Make a card in Hand cost 1 AP less until the end of this turn?"), {"op": "cost_turn", "target": "$c", "n": -1}])],
		# 2026-12-08 sheet: once per turn "You can Destroy a Spell or Trap." (either side; was 1 Debilitate to a unit).
		"abilities": [abil("Destroy a Spell or Trap", [ch({"kind": "backrow", "spell_trap": true}, "u", false, "Destroy a Spell or Trap."), {"op": "destroy", "target": "$u"}])]}
	# Thunderclap Dragon (2026-11-03): "..., then Exhaust this Unit" on its On Destroy: it goes to
	# Exhaust instead of Spent when destroyed undebilitated (as Flying Sandworm 171).
	# 2026-11-18: On Destruction 1 Paralyse to the OPPONENT's units only (was every unit); no extra exhaust line.
	# 2026-12-09 sheet: "Both players take -4 HP Damage for each of their Units." Each player counts their own units (this
	# one included); the opponent's Damage comes first, so if both would reach 0 HP the Thunderclap's controller wins.
	t[173] = {"on": [trig("summoned", [hp("opp", {"count": {"kind": "unit", "side": "opp"}, "mul": -4}), hp("self", {"count": {"kind": "unit", "side": "self"}, "mul": -4})]), trig("destroyed", [all_({"kind": "unit", "side": "opp"}), st("$all", "paralyse")])]}
	t[174] = {"on": [trig("tribute_or_sacrifice", [{"op": "ap", "n": 1}])]}
	# 2026-10-18: the On Destroy DEF gain is no longer optional.
	# 2026-11-24: the On Summon Stance change is optional ("You can").
	# 2026-12-08 sheet: On Summon "You can Destroy a Unit with a Rune." (the Stance change is gone); once per turn "You can
	# remove 1 Rune from a Unit, then apply 1 Rune to a Unit." (as Pickpocket's, 17, without the Damage).
	t[175] = {"on": [trig("summoned", [ch({"kind": "unit", "has_status": "rune"}, "u", true, "Destroy a unit with a Rune?"), {"op": "destroy", "target": "$u"}]),
		# 2026-12-03 sheet: "your Units gain +10 DEF" (no longer "permanently": while each is on the Field).
		trig("destroyed", [all_({"kind": "unit", "side": "self"}), {"op": "stat", "target": "$all", "def": 10}])],
		"abilities": [abil("Move a Rune", [ch({"kind": "unit", "has_status": "rune"}, "r", false, "Remove a Rune from a unit."),
			{"op": "unstatus", "target": "$r", "s": "rune", "n": 1}, ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")])]}
	# 2026-10-18: DEF is effect-determined too (the combined DEF of the other Water units).
	# 2026-11-03: once per turn a Water unit from your Spent into this column; "Adjacent Units cannot
	# declare an Attack" is Zorath's (22) lock on its controller's adjacent units. The Medic is gone.
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Tritu is a 3-cost Unit: ATK/DEF become the combined ATK/DEF of the adjacent Water units.
	# 2026-11-24: a 0/0 Unit that GAINS ATK/DEF equal to the combined ATK/DEF of the Adjacent Water Units (was: becomes).
	t[176] = {"flags": ["adjacent_no_attack"], "on": [trig("summoned", [{"op": "stat", "target": "self", "atk": {"sum_atk": {"kind": "unit", "type": "Water", "adjacent": true}},
			"def": {"sum_def": {"kind": "unit", "type": "Water", "adjacent": true}}}])],
		"abilities": [abil("Add a Water unit from Draw to Hand", [ch({"kind": "draw", "side": "self", "unit_card": true, "type": "Water"}, "c", false, "Add a Water unit from Draw to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	# Card-specific Exhaust recovery (decisions.md): optional, your own Exhaust, current ordinary
	# cost 1 or lower (Extra Deck cards have no ordinary cost and never qualify).
	t[177] = {"flags": ["no_battle_damage"], "aura": [{"to": "self", "atk": 30, "cond": {"my_turn": true}}],
		"on": [trig("destroyed", [ch({"kind": "exhaust", "side": "self", "cost_max": 1}, "u", true, "Move a 1-cost or lower card from your Exhaust to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Fence of the Marked Claw (2026-10-18): an optional Monster search with -1 AP this turn; whenever
	# a Spell is activated (either player's), an optional Rune on any unit.
	# 2026-11-17 (design/card-database-update-2026-11-17.md): Fence of the Marked Claw is a 2-cost Unit: take 10 Damage to add a card from Draw to Hand.
	t[187] = {"abilities": [abil("Take 10 Damage: add a card from Draw to Hand", [ch({"kind": "draw", "side": "self"}, "c", false, "Add a card from Draw to Hand."), {"op": "move", "target": "$c", "to": "hand"}], true, {"hp": 10})]}
	# Drako, Councillor of The Order (2026-10-18): an optional Power search (Draw or Spent) with -1 AP
	# this turn; once per turn destroy any Power, gaining 1 AP when it was your own.
	t[185] = {"on": [trig("summoned", [ch({"kind": "spent_or_draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw or Spent to Hand? It costs 1 AP less this turn."),
			{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}])],
		"abilities": [abil("Destroy a Power (+1 AP if it is yours)", [ch({"kind": "power"}, "u", false, "Destroy a Power. If it is yours, gain 1 AP."),
			{"op": "destroy", "target": "$u"}, {"op": "if", "cond": {"var_owned": "u"}, "then": [{"op": "ap", "n": 1}]}])]}

	_build_2026_11_24_new(t)   # the 22 new cards of the 24 Nov 2026 sheet (ids 210-231)
	_build_2026_12_03_new(t)   # the 3 new cards of the 3 Dec 2026 sheet (ids 233-235)
	_build_2026_12_09_domain(t)   # Domain Tesseract - Type (236) and - Race (244); 10 Dec 2026 (b) sheet
	for id in t:
		_mark_destroy_choices(t[id])   # owner, 14 Dec 2026 (#24)
	return t


## Owner, 14 Dec 2026 (#24: "When selecting a trap/power to destroy, we should not allow selecting one that can't be
## destroyed by effects like snow tiger paladins"): every choice whose cards a later op of the same op list destroys
## gets the selector flag "destroyable" (EffectEngine._matches -> destroyable_for), so it never offers a card that
## cannot be destroyed. Walks the whole entry (spell, trap, triggers, abilities, mode options, if branches). The flag is
## only a filter: the card text and the choice's prompt are unchanged.
static func _mark_destroy_choices(node: Variant) -> void:
	if node is Dictionary:
		for k in node:
			_mark_destroy_choices(node[k])
	elif node is Array:
		var ops: Array = node
		for i in ops.size():
			var op: Variant = ops[i]
			if op is Dictionary and String(op.get("op", "")) == "choose" and op.has("as") and op["sel"] is Dictionary \
					and _destroys_var(ops.slice(i + 1), "$" + String(op["as"])) and not op.is_read_only():
				var sel: Dictionary = (op["sel"] as Dictionary).duplicate()
				sel["destroyable"] = true
				op["sel"] = sel
			_mark_destroy_choices(op)


## True when an op of `ops` (or nested in them) destroys the cards of variable `ref` ("$u"). Plan B's op names none:
## it destroys "$u".
static func _destroys_var(ops: Array, ref: String) -> bool:
	for op in ops:
		if not (op is Dictionary):
			continue
		var kind := String(op.get("op", ""))
		if kind == "destroy" and (op.get("target") == ref or op.get("and") == ref):
			return true
		if kind == "plan_b" and ref == "$u":
			return true
		for k in op:
			if op[k] is Array and _destroys_var(op[k], ref):
				return true
			if op[k] is Dictionary and op[k].has("ops") and op[k]["ops"] is Array and _destroys_var(op[k]["ops"], ref):
				return true
	return false


## The 22 new cards of the owner's 24 Nov 2026 sheet (rules/sources/RLDB Master - Card Database (2026-11-24).csv,
## ids 210-231; texts in data/cards.json). Tests: tests/unit/cards/cards_db_update_2026_11_24_new_test.gd.
static func _build_2026_11_24_new(t: Dictionary) -> void:
	# ------------------------------------------------------------ Powers
	# The Old Way: while your Extra Deck holds no Fusion, Arcane or Spirit Unit, your Units in Hand cost 1 AP less
	# (copies do not stack, like Reinforcements). 2026-12-03 sheet: it can only be activated while your Extra Deck holds
	# no cards (GameCore.power_play_blocked); on the Field "Your 2 and 3 Cost Units cost -1 AP" (GameCore.old_way_applies).
	t[210] = {"flags": ["old_way"]}
	# Prophecy of FATE: On Play, with 3 other copies (by id) of it under your control, you win (owner ruling); once
	# per turn 1 Curse, Debilitate, Infiltrate or Pierce to a unit.
	# 2026-12-08 sheet: "1 Curse, Reveal, 1 Infiltrate or 1 Pierce" (Reveal replaced Debilitate; gone again 9 Dec).
	var others := {"count": {"kind": "power", "side": "self", "card_id": 211, "not_self": true}, "min": 3}
	var prophecy := trig("played", [{"op": "require", "cond": others}, {"op": "win_game", "reason": "fulfils the Prophecy of FATE"}], "self", "On Play")
	prophecy["filter"] = others
	# 2026-12-09 sheet: start of turn "You can add a Power from Draw to Hand."; once per turn "1 Nimble, 1 Pierce, 1
	# Infiltrate or 1 Curse" (Reveal is gone).
	t[211] = {"on": [prophecy, trig("start_turn", [ch({"kind": "draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw to Hand?"),
			{"op": "move", "target": "$c", "to": "hand"}], "own_turn", "start of turn")],
		"abilities": [abil("Apply 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": [
			{"label": "1 Nimble", "ops": [st("$u", "nimble")]}, {"label": "1 Pierce", "ops": [st("$u", "pierce")]},
			{"label": "1 Infiltrate", "ops": [st("$u", "infiltrate")]}, {"label": "1 Curse", "ops": [st("$u", "curse")]}]}])]}
	# Mirror of Metamorphosis: once per turn declare a Race; 2026-12-03 (owner): continuous: while this Power
	# is on the Field every Unit on the Field (summoned later too) is that Race; a new declaration replaces it and
	# Races revert when the Power leaves the Field (GameCore.looking_glass_race; was a one-off permanent change).
	t[212] = {"flags": ["looking_glass"], "abilities": [abil("Declare a Race: all units on the Field become it", [{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."},
		{"op": "glass_race", "var": "race"}])]}
	# Faustian Pact: a Summon from the Extra Deck (the pile the unit came from, SummonOps._op_summoned).
	# 2026-12-03 sheet: your own Summon from the Extra Deck also draws a card.
	var own_extra := trig("any_summoned", [{"op": "ap", "n": 1}, {"op": "draw", "n": 1}], "mine", "you summoned from the Extra Deck")
	own_extra["filter"] = {"event_from": "extra"}
	var their_extra := trig("any_summoned", [{"op": "destroy", "target": "self", "keep_going": true}, hp("self", -10)], "theirs", "your opponent summoned from the Extra Deck")
	their_extra["filter"] = {"event_from": "extra"}
	t[213] = {"on": [own_extra, their_extra]}

	# ------------------------------------------------------------ Units
	# Demolitions Gremlin: On Destruction your units adjacent to the zone it left are destroyed, then the unit that
	# destroyed it (only a unit still on the Field: battle, or a unit's effect).
	# 2026-12-03 sheet: "Destroy your Adjacent Units and the Unit that Destroyed this Unit": one destruction of both.
	t[214] = {"on": [trig("destroyed", [{"op": "adjacent_of_orig", "as": "adj"}, all_({"kind": "unit", "in": "event.by"}, "killer"),
		{"op": "destroy", "target": "$adj", "and": "$killer"}])]}
	# Fledgling Cosmic Dragon: Sacrificed or Tributed: 1 Nimble to a unit (as t[74]).
	t[215] = {"on": [trig("tribute_or_sacrifice", [ch({"kind": "unit"}, "u", false, "Apply 1 Nimble to a unit."), st("$u", "nimble")])]}
	# Draconic Outcast: once per turn the Burn on a unit is doubled (in place, not a new application).
	t[216] = {"abilities": [abil("Double Burn: double the Burn on a unit", [ch({"kind": "unit", "has_status": "burn"}, "u", false, "Double the Burn on a unit."),
		{"op": "double_status", "target": "$u", "s": "burn"}])]}
	# Phoenix Golem: you sacrificed a unit adjacent to it: optionally add a unit with its Type OR Race (owner ruling;
	# as it was when sacrificed) from Draw to Hand.
	var golem := trig("any_sacrificed", [ch({"kind": "draw", "side": "self", "unit_card": true, "type_or_race_of_event": true}, "c", true,
		"Add a unit with the same Type or Race from Draw to Hand?"), {"op": "move", "target": "$c", "to": "hand"}], "mine", "you sacrificed an adjacent unit")
	golem["filter"] = {"event_adjacent": true}
	t[217] = {"on": [golem]}
	# Kingpin of the Marked Claw: once per turn, take 10 HP Damage to Exhaust a card from the opponent's Spent.
	# 2026-12-09 sheet: start of turn "You can apply 1 Infiltrate to an Adjacent Unit." (your own, as every Adjacent).
	t[218] = {"on": [trig("start_turn", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Infiltrate to an adjacent unit?"),
			st("$u", "infiltrate")], "own_turn", "start of turn")],
		"abilities": [abil("Exhaust (10 HP): exhaust a card from your opponent's Spent", [ch({"kind": "spent", "side": "opp"}, "u", false,
		"Exhaust a card from your opponent's Spent."), {"op": "move", "target": "$u", "to": "exhaust"}], true, {"hp": 10})]}
	# Underworld King: optional 8 Burn On Summon; once per turn a Power from your Spent or Draw to Hand.
	t[219] = {"on": [trig("summoned", [ch({"kind": "unit"}, "u", true, "Apply 8 Burn to a unit?"), st("$u", "burn", 8)])],
		"abilities": [abil("Find Power: add a Power from Draw or Spent to Hand", [ch({"kind": "spent_or_draw", "side": "self", "category": ["power"]}, "c", false,
			"Add a Power from your Draw or Spent to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	# Parasitic Carnivore Plant: not destroyed by battle with an Earth unit (EffectEngine.destroy,
	# BattleOps._battle_survives). 2026-12-02 (owner: "Parasite should be on summon"): On Summon you can change every
	# unit on the Field (both sides, itself included) to Earth Type, permanently (owner ruling of 24 Nov); asked only
	# while a unit is not Earth. The once-per-turn ability is gone.
	t[220] = {"flags": ["battle_immune_earth"],
		"on": [trig("summoned", [{"op": "confirm", "prompt": "Change all units on the Field to Earth Type?",
				"cond": {"count": {"kind": "unit", "type_not": "Earth"}, "min": 1}},
			all_({"kind": "unit"}), {"op": "set_type_to", "target": "$all", "type": "Earth"}])]}

	# ------------------------------------------------------------ Fusion
	# Succubus Harpie (Monster Unit + Light Unit): the opponent sacrificed a unit: they lose 1 AP; On Destruction +1 AP
	# at the start of its controller's next turn.
	t[221] = {"fusion": [{"race": "Monster"}, {"type": "Light"}],
		"on": [trig("any_sacrificed", [{"op": "ap", "n": -1, "who": "opp"}], "theirs", "your opponent sacrificed a unit"),
			trig("destroyed", [{"op": "ap", "n": -1, "next_turn": true}])],   # 2026-12-09 sheet: lose -1 AP (was gain +1)
		"abilities": [abil("Apply 1 Nimble to this unit", [st("self", "nimble")])]}   # 2026-12-09 sheet

	# ------------------------------------------------------------ Arcane
	# Noble Arthur: On Summon, optionally double the Runes on a unit (in place; no "rune_applied" window).
	t[222] = {"on": [trig("summoned", [ch({"kind": "unit", "has_status": "rune"}, "u", true, "Double the Runes on a unit?"),
		{"op": "double_status", "target": "$u", "s": "rune"}])]}
	# Tiger Mage: Protecting a unit: your Powers cost 1 AP less; Protected by a unit: your Powers cannot be Destroyed
	# (GameCore.tiger_mage_active).
	t[223] = {"flags": ["tiger_mage"]}
	# Leah: On Summon 1 Eternal and 1 Pierce on itself; once per turn a card in your Hand permanently costs 1 AP less
	# (as Tyde, 172).
	t[224] = {"on": [trig("summoned", [st("self", "eternal"), st("self", "pierce")])],
		"abilities": [abil("Cut Cost: permanently reduce the cost of a card in your Hand by 1 AP", [ch({"kind": "hand", "side": "self"}, "c", false,
			"Permanently reduce the cost of a card in your Hand by 1 AP."), {"op": "cost_perm", "target": "$c", "n": -1}])]}

	# ------------------------------------------------------------ Traps
	# Spirit Capture Jar: the opponent summoned a Spirit Unit: destroy it, then optionally move a Spirit Unit from YOUR
	# Exhaust to YOUR Extra Deck (owner ruling).
	t[225] = {"trap": {"when": "summon", "summon_category": "spirit", "cond": {"event_card_destroyable": true},
		"ops": [{"op": "destroy", "target": "event.card"},
			ch({"kind": "exhaust", "side": "self", "category": ["spirit"]}, "s", true, "Move a Spirit unit from your Exhaust to your Extra Deck?"),
			{"op": "move", "target": "$s", "to": "extra"}]}}
	# Spell Nullification: the opponent activated a Spell (cast or set). 2026-12-03 sheet: "Negate the activation."
	# only: the Exhaust and the opponent's +1 AP are gone. Owner ruling (2026-12-03): the negated Spell still goes to
	# Spent (MatchEngine._op_check_negated) and its AP is not refunded.
	t[226] = {"trap": {"when": "activate", "spell_only": true, "negates": true, "cond": {"event_card_destroyable": true},
		"ops": [{"op": "negate"}]}}
	# Localised Fissure (was The Ol' Switcheroo). 2026-12-03 sheet: only an Attack declared by the opponent's Unit in
	# this Column (`attacker_column`), and it changes the Stance of a Unit in this Column (either side). The attack then
	# resolves by the stances it finds (BattleOps._op_battle).
	t[227] = {"trap": {"when": "attack", "attacker_column": true, "ops": [ch({"kind": "unit", "column": true}, "u", false, "Change the Stance of a unit in this column."), {"op": "stance", "target": "$u"}]}}

	# ------------------------------------------------------------ Spells
	# Instant Gratification: +2 AP now; at the start of your next turn -2 AP and no Battle Phase that turn.
	# 2026-12-10 sheet: the 10 Damage moved out of the delayed effect to On Leave, "If this Spell leaves the Field: you
	# take -10 HP Damage" (`leave_hp`, GameCore.move_to_pile). A Spell leaves the Field when it is used (a cast one
	# resolving in limbo, or a set one activated), negated or destroyed while set, as Street Venom's On Leave; so the
	# Damage now lands as the Spell goes to Spent, not next turn.
	t[228] = {"leave_hp": -10, "spell": [{"op": "ap", "n": 2}, {"op": "delay", "ops": [{"op": "ap", "n": -2}, {"op": "no_battle"}]}]}
	# Obsessive Gratification: "you must Transform this Spell": it becomes Shameful Regret (232) and is played into a
	# free Power zone (SpecialOps._op_become_power).
	# 2026-12-02 (owner: "should make all your cards cheaper not just in your hand"): "Until the end of this turn:
	# your cards cost -1 AP" is a player-wide change (SpecialOps._op_cost_turn_all): every card you play this turn
	# costs 1 AP less, the cards drawn or searched later in the turn included (was: the cards in Hand as it resolved).
	# 2026-12-10 sheet: "Move one of your Powers from the Field to Hand" is gone. Owner: with every Power zone taken, the
	# player must pick one of their Powers to send to Spent and Shameful Regret takes its place (`replace`, a mandatory
	# pick). It is a replacement, not a Destroy: "cannot be Destroyed" does not stop it and nothing that triggers on a
	# Destroy fires. A Shameful Regret already there (every one came from an Obsessive Gratification) cannot be picked
	# (`keep_ids`); with only those, there is no zone and the Spell finishes as a Spell.
	t[229] = {"spell": [{"op": "cost_turn_all", "n": -1}, {"op": "become_power", "replace": true, "keep_ids": [232]}]}
	# Shameful Regret (transformation-only Power of 229): its controller starts each turn with 1 AP less while it is on
	# the Field (MatchEngine._start_turn; each copy counts). 2026-12-03 sheet: "This Power cannot be Destroyed."
	# (`indestructible`, EffectEngine.destroy).
	t[232] = {"flags": ["shameful_regret", "indestructible"]}
	# Contracted Sweeper: destroy a Spell/Trap (either side; never itself when activated from a set zone).
	t[230] = {"spell": [ch({"kind": "backrow", "spell_trap": true, "not_self": true}, "u", false, "Destroy a Spell or Trap."), {"op": "destroy", "target": "$u"}]}
	# Taunt: your Defense-stance unit against their Attack-stance unit (SpecialOps._op_taunt); both must exist
	# (`spell_cond` checks the second choice before the Spell can be cast).
	t[231] = {"spell_cond": {"count": {"kind": "unit", "side": "opp", "stance": "atk"}, "min": 1},
		"spell": [ch({"kind": "unit", "side": "self", "stance": "def"}, "a", false, "Choose a Defense-stance unit you control."),
			ch({"kind": "unit", "side": "opp", "stance": "atk"}, "b", false, "Choose an Attack-stance unit your opponent controls."),
			{"op": "taunt", "mine": "$a", "theirs": "$b"}]}


## The 3 new cards of the owner's 3 Dec 2026 sheet (rules/sources/Legion Master - Card Database (2026-12-03).csv,
## ids 233-235; texts in data/cards.json). Tests: tests/unit/cards/cards_db_update_2026_12_03_test.gd.
static func _build_2026_12_03_new(t: Dictionary) -> void:
	# Reaper Crab: On Summon you can apply 1 Pierce to itself. When it destroys one of the opponent's units,
	# it gets Medic equal to the Damage the opponent took from that battle (the event's `battle_damage`, recorded by
	# BattleOps._op_battle; nothing when no Damage was dealt, e.g. by an effect or against a Defense-stance unit
	# without Pierce).
	t[233] = {"on": [trig("summoned", [yes("Apply 1 Pierce to this unit?"), st("self", "pierce")]),
		trig("destroyed_opp_unit", [st("self", "medic", {"event_num": "battle_damage"})], "self", "destroyed an opponent's unit")]}
	# Bottomless Sinkhole: On Summon 1 Cleanse on itself. Whenever one of its controller's units is Sacrificed (the sacrifice action;
	# not a Tribute), 2 Medic on itself and +4 ATK/DEF (no stated duration: while it is on the Field).
	t[234] = {"on": [trig("summoned", [st("self", "cleanse")]),
		trig("any_sacrificed", [st("self", "medic", 2), {"op": "stat", "target": "self", "atk": 4, "def": 4}], "mine", "your unit was sacrificed")]}
	# An Auspicious Premonition (Spell): declare one of the card names in your own deck (SpecialOps._op_declare_name; the
	# bot declares the name it most likely draws), draw a card; the declared card costs 2 AP less until the end of this
	# turn, any other card is discarded (Hand to Spent) and you take 10 Damage (SpecialOps._op_premonition).
	t[235] = {"spell": [{"op": "declare_name", "as": "nm", "prompt": "Declare a card name."}, {"op": "premonition", "var": "nm", "n": -2, "hp": -10}]}


## Domain Tesseract: each sub-effect's condition, "If you have 2 or more Units of the following Types [Races] and only
## Units of that Type [Race]" (GameCore.domain_cond_met).
const DOMAIN_MIN_UNITS := 2


## A sub-effect of a Domain Tesseract (2026-12-10 b): its line's tag `key` ("WATER", "GOD": "● WATER: ..." in the card's
## Ongoing text), its condition (`by` "type" or "race", value `x`, DOMAIN_MIN_UNITS) plus what its effect needs
## (`extra`: "locks", "opp_units_min", "leave_damage", "tribute_type" / "tribute_ap").
static func domain_sub(key: String, by: String, x: String, extra: Dictionary = {}) -> Dictionary:
	var dom := {"key": key, by: x, "min": DOMAIN_MIN_UNITS}
	dom.merge(extra)
	return dom


## An ability or trigger of a Domain Tesseract usable only while its sub-effect `key` is active (EffectEngine "domain").
static func domain_gated(e: Dictionary, key: String, field: String = "cond") -> Dictionary:
	var c: Dictionary = e.get(field, {}).duplicate()
	c["domain"] = key
	e[field] = c
	return e


## The Domain Tesseracts (texts in data/cards.json). Tests: tests/unit/rules/rules_domain_tesseract_test.gd.
## 2026-12-10 (b) (owner's "Changes (8)" sheet): Domain Tesseract - Type (236) and - Race (244), 1 AP Powers, have one
## Ongoing text: "If you have 2 or more Units of the following Types [Races] and only Units of that Type [Race], then
## the following Effect becomes active:" and one line per Type [Race]. Their 13 versions (237-243, 245-250) are deleted
## and so is the Transform. Each line is a sub-effect (`domains`), active while its condition holds for the Power's
## controller (GameCore.domain_active_subs, read live); its "Once per turn" part is an ability offered only then. The
## effects are the deleted versions' (9 Dec batch 4 and the owner's rulings of 9 Dec), unchanged except as noted.
## Several Tesseracts may be in play (no "only one" restriction since 9 Dec batch 4); each applies on its own.
static func _build_2026_12_09_domain(t: Dictionary) -> void:
	# ● FIRE: "Once per turn: you can make your opponent take -6 HP Damage, then you Heal +6 HP."
	var fire := domain_gated(abil("Fire: deal 6 Damage, heal 6 HP", [hp("opp", -6), hp("self", 6)]), "FIRE")
	# ● LIGHTNING: "If your opponent activates a Spell, Trap or Power: your opponent takes -6 HP Damage." A Spell cast or
	# activated from a set zone, a Trap activated, a Power played (activated) from Hand or by an effect, and (owner, 9 Dec
	# 2026) a Power's ability activated (its "effect_activated", which only a Power counts here: a Spell's own activation
	# already fires "spell_activated").
	var lightning := []
	for ev in ["spell_activated", "trap_activated", "power_played"]:
		var lt := trig(ev, [hp("opp", -6)], "any", "your opponent activated a Spell, Trap or Power")
		lt["filter"] = {"event_by_opp": true}
		lightning.append(domain_gated(lt, "LIGHTNING", "filter"))
	var lp := trig("effect_activated", [hp("opp", -6)], "any", "your opponent activated a Power's ability")
	lp["filter"] = {"and": [{"event_by_opp": true}, {"event_card_category": "power"}, {"event_ability": true}]}
	lightning.append(domain_gated(lp, "LIGHTNING", "filter"))
	# ● LIGHT: "Once per turn: you can Reveal all Spells and Traps." (both sides; offered while one is not Revealed).
	var light := abil("Light: Reveal all Spells and Traps", [all_({"kind": "backrow", "spell_trap": true}), rv("$all")])
	light["cond"] = {"count": {"kind": "backrow", "spell_trap": true, "revealed": false}, "min": 1}
	domain_gated(light, "LIGHT")
	# ● PHYSICAL: "Once per turn: you can move a card from Draw or Spent to the top of Draw." Offered while its controller
	# has a card in Draw or Spent.
	var physical := abil("Physical: move a card to the top of Draw", [ch({"kind": "spent_or_draw", "side": "self"}, "c", false,
		"Choose a card to put on top of your Draw."), {"op": "move", "target": "$c", "to": "draw_top"}])
	physical["cond"] = {"count": {"kind": "spent_or_draw", "side": "self"}, "min": 1}
	domain_gated(physical, "PHYSICAL")
	t[236] = {"domains": [
		# ● WATER: "If your opponent has 3 or more Units: your opponent cannot Summon Units." Every Summon (normal,
		# special, Fusion, Arcane, Spirit, and a Unit's Transform, which is a Summon); GameCore.domain_lock_reason.
		domain_sub("WATER", "type", "Water", {"locks": ["summon"], "opp_units_min": 3}),
		domain_sub("FIRE", "type", "Fire"),
		# ● EARTH: "If you Tribute an Earth Unit: gain +1 AP." (SummonOps._op_tribute; a Tribute, not a Sacrifice).
		domain_sub("EARTH", "type", "Earth", {"tribute_type": "Earth", "tribute_ap": 1}),
		domain_sub("LIGHTNING", "type", "Lightning"),
		domain_sub("LIGHT", "type", "Light"),
		# ● DARK: "If your card leaves the Field: take -3 HP Damage. If your opponent's card leaves the Field: your
		# opponent takes -3 HP Damage." (GameCore.move_to_pile / domain_leave_damage).
		domain_sub("DARK", "type", "Dark", {"leave_damage": 3}),
		domain_sub("PHYSICAL", "type", "Physical"),
	], "abilities": [fire, light, physical], "on": lightning}
	# ● GOD: "Once per turn: you can take -10 HP Damage to make a Unit gain +10 ATK." (no duration: while on the Field).
	var god := domain_gated(abil("God: take 10 Damage, a unit gains +10 ATK", [ch({"kind": "unit"}, "u", false, "Choose a unit to gain +10 ATK."),
		{"op": "stat", "target": "$u", "atk": 10}], true, {"hp": 10}), "GOD")
	# The Race lines lock both players (GameCore.domain_lock_reason).
	t[244] = {"domains": [
		domain_sub("MAGE", "race", "Mage", {"locks": ["spells"]}),            # cannot set or activate Spells
		domain_sub("DRAGON", "race", "Dragon", {"locks": ["powers"]}),        # cannot activate Powers: play them nor use their effects (owner, 10 Dec 2026)
		domain_sub("WARRIOR", "race", "Warrior", {"locks": ["traps"]}),       # cannot set or activate Traps
		domain_sub("BEAST", "race", "Beast", {"locks": ["unit_effects"]}),    # cannot activate Unit Effects
		domain_sub("MONSTER", "race", "Monster", {"locks": ["tribute"]}),     # cannot Tribute Units
		domain_sub("GOD", "race", "God"),
	], "abilities": [god]}

