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
##
## The card texts are data (data/cards.json). The comment above an entry names the card and says only what its text and
## its ops do not. An ATK/DEF change with no stated duration lasts while the Unit is on the Field.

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


## How much of card `id` the engine plays: "full", "partial" or "unimplemented".
static func support_status(id: int) -> String:
	var d := CardDB.get_def(id)
	if d["category"] == "basic_unit":
		return "full"
	var e := get_entry(id)
	if e.is_empty():
		return "unimplemented"
	return e.get("impl", "full")


# ---------------------------------------------------------------- helpers: ops

## `chooser` "opp": the opponent chooses (Yamata's On Destruction).
static func ch(sel: Dictionary, as_name: String = "t", optional: bool = false, prompt: String = "", chooser: String = "") -> Dictionary:
	var op := {"op": "choose", "sel": sel, "as": as_name, "optional": optional}
	if prompt != "":
		op["prompt"] = prompt
	if chooser != "":
		op["chooser"] = chooser
	return op


static func st(target: Variant, s: String, n: Variant = 1) -> Dictionary:
	return {"op": "status", "target": target, "s": s, "n": n}


## Reveal the target set Spells/Traps (EffectOps._op_reveal).
static func rv(target: Variant) -> Dictionary:
	return {"op": "reveal", "target": target}


## Status on "the Unit that Destroyed it": skipped when the destroyer was not a unit on the Field.
static func by_unit_st(s: String, n: Variant) -> Dictionary:
	return {"op": "status", "target": "event.by", "s": s, "n": n, "unit_only": true}


static func all_(sel: Dictionary, as_name: String = "all") -> Dictionary:
	return {"op": "all", "sel": sel, "as": as_name}


static func yes(prompt: String) -> Dictionary:
	return {"op": "confirm", "prompt": prompt}


static func need(var_name: String) -> Dictionary:
	return {"op": "require", "var": var_name}


static func hp(who: String, n: Variant) -> Dictionary:
	return {"op": "hp", "who": who, "n": n}


## `ops` only while another Unit of the controller is in this column (the Tag Teams).
static func tag_team(ops: Array) -> Array:
	return [{"op": "require", "cond": {"other_in_column": true}}] + ops


# ---------------------------------------------------------------- helpers: triggers and abilities

static func trig(when: String, ops: Array, scope: String = "self", text: String = "") -> Dictionary:
	return {"when": when, "ops": ops, "scope": scope, "text": text if text != "" else when.replace("_", " ")}


## Trigger `trigger`, set off only while condition `cond` holds.
static func only_if(trigger: Dictionary, cond: Dictionary) -> Dictionary:
	trigger["filter"] = cond
	return trigger


static func abil(label: String, ops: Array, opt: bool = true, cost: Dictionary = {}) -> Dictionary:
	return {"label": label, "ops": ops, "opt": opt, "cost": cost}


## Ability `ability`, usable only while condition `cond` holds.
static func only_while(ability: Dictionary, cond: Dictionary) -> Dictionary:
	ability["cond"] = cond
	return ability


const TRANSFORM_LABEL := "Transform this unit"


## The on-card Transform action of a unit whose Transform condition is a state (`cond`); `then` is what its Transform
## text does after transforming. MatchEngine._op_transform; validated as a Summon (Setup or Recovery Phase only). A unit
## whose Transform condition is "At the start of your turn" has `transform_at_start` in its entry instead.
## `pre` are the ops of a Transform cost paid before transforming ("You can lose 2 AP to Transform"); a leading choice in
## it is cancellable. `cost` is checked when the action is validated (MatchEngine._ability_check: enough AP) and is paid
## by `pre`, not again.
static func transform_abil(cond: Dictionary, then: Array = [], pre: Array = [], cost: Dictionary = {}) -> Dictionary:
	var a := {"label": TRANSFORM_LABEL, "ops": pre + [{"op": "transform", "then": then}], "opt": false, "cost": cost, "transform": true}
	if not cond.is_empty():
		a["cond"] = cond
	return a


# ---------------------------------------------------------------- what several cards share

const COL_OTHER := {"kind": "unit", "side": "self", "column": true, "not_self": true}
const OPP_3_UNITS := {"count": {"kind": "unit", "side": "opp"}, "min": 3}
## "1 of any Buff" to a Unit ($u). Retain is left out: it only acts on a card in Hand.
const ANY_BUFF := [
	{"label": "1 Shield", "ops": [{"op": "status", "target": "$u", "s": "eternal", "n": 1}]},
	{"label": "1 Pierce", "ops": [{"op": "status", "target": "$u", "s": "pierce", "n": 1}]},
	{"label": "1 Cleanse", "ops": [{"op": "status", "target": "$u", "s": "cleanse", "n": 1}]},
	{"label": "1 Medic", "ops": [{"op": "status", "target": "$u", "s": "medic", "n": 1}]},
	{"label": "1 Infiltrate", "ops": [{"op": "status", "target": "$u", "s": "infiltrate", "n": 1}]},
	{"label": "1 Nimble", "ops": [{"op": "status", "target": "$u", "s": "nimble", "n": 1}]},
]
## "1 of any Debuff" to a Unit ($u).
const ANY_DEBUFF := [
	{"label": "1 Burn", "ops": [{"op": "status", "target": "$u", "s": "burn", "n": 1}]},
	{"label": "1 Paralyse", "ops": [{"op": "status", "target": "$u", "s": "paralyse", "n": 1}]},
	{"label": "1 Curse", "ops": [{"op": "status", "target": "$u", "s": "curse", "n": 1}]},
	{"label": "1 Poison", "ops": [{"op": "status", "target": "$u", "s": "poison", "n": 1}]},
	{"label": "1 Blind", "ops": [{"op": "status", "target": "$u", "s": "blind", "n": 1}]},
	{"label": "1 Debilitate", "ops": [{"op": "status", "target": "$u", "s": "debilitate", "n": 1}]},
]
const GOD_SUMMON := [{"op": "status", "target": "self", "s": "eternal", "n": 1}, {"op": "status", "target": "self", "s": "cleanse", "n": 1}]
## Gord, Monk of Bravery (39): "cannot be Destroyed by Battle with a Unit with 22 ATK or more". Read by the
## `battle_immune_high_atk` checks (EffectEngine.battle_immunity, BattleOps._battle_survives, BotForecast).
const HIGH_ATK_IMMUNE := 22


## The Souls' On Summon: 1 Shield and 1 Cleanse to one Adjacent `type` Unit the controller chooses; nothing happens (and
## nothing is asked) while there is none.
static func soul_summon(type: String) -> Array:
	var pick := ch({"kind": "unit", "side": "self", "adjacent": true, "type": type}, "u", false, "Apply 1 Shield and 1 Cleanse to an adjacent %s unit." % type)
	pick["quiet"] = true
	return [pick, need("u"), st("$u", "eternal"), st("$u", "cleanse")]


## "If this Unit is Sacrificed or Tributed: you can apply `n` `s` to a Unit": optional and targeted, any unit on the Field
## (the unit just summoned with it included).
static func tributed_apply(s: String, n: int = 1) -> Dictionary:
	return trig("tribute_or_sacrifice", [ch({"kind": "unit"}, "u", true, "Apply %d %s to a unit?" % [n, CardDB.status_name(s)]), st("$u", s, n)],
		"self", "sacrificed or tributed")


## "Once per turn: you can apply 1 `s` to a Unit in this Column" (Tag Teams F, W and J).
static func col_apply(s: String) -> Dictionary:
	return abil("Apply 1 %s to a unit in this column" % CardDB.status_name(s), [ch({"kind": "unit", "column": true}, "u"), st("$u", s)])


## Soul of Crashing Ocean (160): the cancellable choice of one Divine Serpent part (`id`) into var `v`, Exhausted as part
## of the Transform cost.
static func _serpent_cost(id: int, v: String, part: String) -> Dictionary:
	var c := ch({"kind": "unit", "side": "self", "card_id": id}, v, false, "Exhaust Divine Serpent - %s to Transform." % part)
	c["cancellable"] = true
	return c


# ---------------------------------------------------------------- the table

static func _build() -> Dictionary:
	var t := {}
	_units(t)
	_spells(t)
	_traps(t)
	_powers(t)
	_domain_tesseracts(t)
	_fusions(t)
	_arcanes(t)
	_spirits(t)
	for id in t:
		_mark_destroy_choices(t[id])
	return t


## Units (Main Deck, and transformation-only forms).
static func _units(t: Dictionary) -> void:
	# Tag Team - L.
	t[6] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["trap"]}, "c", true, "Add a Trap from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	# Tag Team - B.
	t[7] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["spell"]}, "c", true, "Add a Spell from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	# Tag Team - S.
	t[8] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))]}
	# Tag Team - F. The partner's current cost, so one with no AP cost matches nothing.
	t[9] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "cost_eq": {"cost_of": "$col"}}, "c", true, "Add a unit with the same Cost from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))], "abilities": [col_apply("paralyse")]}
	# Tag Team - W.
	t[10] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "race_eq": "$col"}, "c", true, "Add a unit with the same Race from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))], "abilities": [col_apply("debilitate")]}
	# Tag Team - J. A partner with no Type matches nothing.
	t[11] = {"on": [trig("summoned", tag_team([all_(COL_OTHER, "col"),
		ch({"kind": "draw", "side": "self", "unit_card": true, "type_eq": "$col"}, "c", true, "Add a unit with the same Type from Draw to Hand? It costs 1 AP less this turn."),
		{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}]))], "abilities": [col_apply("curse")]}
	# Tag Team - X. 20 ATK or less is the printed ATK, as for any card in a pile.
	t[12] = {"on": [trig("summoned", tag_team([yes("Draw a card and gain +1 AP?"), {"op": "draw", "n": 1}, {"op": "ap", "n": 1}]))],
		"abilities": [abil("Lose 1 AP: summon a unit with 20 ATK or less from your Spent in this column", [
			ch({"kind": "spent", "side": "self", "unit_card": true, "atk_max": 20}, "u", false, "Summon a unit with 20 ATK or less from your Spent into this column."),
			{"op": "summon", "target": "$u", "place": "column", "stance": "choose"}], true, {"ap": 1})]}
	# Chaos Witch. The change is one-shot: this Unit and every Mage on the Field (both sides) keep the chosen Type
	# until something changes it again.
	t[13] = {"abilities": [abil("Change this unit's Type: all Mage units become it", [{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"},
			{"op": "set_type", "target": "self", "var": "ty"}, all_({"kind": "unit", "race": "Mage", "not_self": true}), {"op": "set_type", "target": "$all", "var": "ty"}])],
		"on": [trig("destroyed", [yes("Change an opponent's unit to a Type of your choosing?"), ch({"kind": "unit", "side": "opp"}, "u"), need("u"),
			{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"}, {"op": "set_type", "target": "$u", "var": "ty"}])]}
	# Avatar of the Flame Spirit.
	t[14] = {"on": [tributed_apply("eternal"),
		trig("destroyed_opp_unit", [ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")], "mine", "you destroyed an opponent's unit"),
		trig("destroyed", [by_unit_st("burn", 10)])]}
	# Alasdair the Invoker. Its controller's Arcane Summon while it is on the Field marks it (GameCore.mark); marked,
	# it may transform back into the Inventor (40).
	t[15] = {"on": [only_if(trig("any_summoned", [{"op": "mark", "name": "arcane_summoned"}], "mine", "you Arcane Summoned"), {"event_category": "arcane"}),
		tributed_apply("pierce")],
		"abilities": [abil("Lose 1 AP: apply 2 Rune to this unit", [st("self", "rune", 2)], true, {"ap": 1}),
			transform_abil({"self_mark": "arcane_summoned"})]}
	# Edwin, Initiatus of The Order. It transforms while its controller's Tyrant's Lantern (179) affects it, as
	# Solomon (37).
	t[16] = {"on": [trig("destroyed_opp_unit", [st("self", "rune")], "mine", "you destroyed an opponent's unit")],
		"abilities": [transform_abil({"self_lantern": true})]}
	# Pickpocket of the Marked Claw.
	t[17] = {"abilities": [abil("Take 6 Damage: move a Rune", [ch({"kind": "unit", "has_status": "rune"}, "r", false, "Remove a Rune from a unit."),
		{"op": "unstatus", "target": "$r", "s": "rune", "n": 1}, ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")], true, {"hp": 6})]}
	# Corrupted Narzyl.
	t[18] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 1 Paralyse to a unit in this column?"), st("$u", "paralyse")]),
		trig("destroyed_opp_unit", [st("self", "rune", {"cost_of": "event.victim"})], "self", "destroyed an opponent's unit")]}
	# Shapeshifter Loak. It copies ATK/DEF only, not Race or Type, and shows the copied Unit's art while on the Field.
	t[19] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "opp", "unprotected": true, "column": true}, "u", false, "Choose an opponent's unprotected unit in this column."),
		need("u"), st("$u", "curse"), {"op": "copy_stats", "from": "$u", "art": true}]),
		trig("destroyed", [ch({"kind": "unit", "race": "Mage", "column": true}, "u", true, "Apply 1 Shield to a Mage unit in this column?"), st("$u", "eternal")])]}
	# Courageous Soldier.
	t[20] = {"on": [trig("summoned", [{"op": "copy_all_buffs"}]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 of any Buff to a unit?"), need("u"),
			{"op": "mode", "options": ANY_BUFF, "optional": true}])],
		"aura": [{"to": "self", "atk": {"count": {"kind": "unit", "side": "opp"}, "mul": 4}, "def": {"count": {"kind": "unit", "side": "opp"}, "mul": 4}}]}
	# Shen the World Dragon. In Attack Stance the effect does not apply, so it does not trigger at all; the `if`
	# checks again as it resolves. No duration is stated: the loss lasts while that Unit is on the Field.
	t[21] = {"flags": ["no_tribute"], "on": [
			only_if(trig("any_summoned", [{"op": "if", "cond": {"self_def": true}, "then": [{"op": "stat", "target": "event.unit", "atk": -8}]}],
				"theirs", "your opponent summoned a unit"), {"self_def": true})],
		"aura": [{"to": "self", "atk": {"pile": "exhaust", "who": "both", "mul": 4}, "def": {"pile": "exhaust", "who": "both", "mul": 4}}]}
	# Zorath, Shadow of the World.
	t[22] = {"flags": ["adjacent_no_attack", "no_tribute"], "on": [trig("destroyed", [hp("self", 8)])]}
	# Auric the Divine Father.
	t[23] = {"flags": ["no_tribute"],
		"abilities": [abil("Take 8 Damage: destroy a Spell or Trap, or a unit gains +8 ATK", [{"op": "mode", "options": [
			{"label": "Destroy a Spell or Trap", "ops": [ch({"kind": "backrow", "spell_trap": true}, "u"), {"op": "destroy", "target": "$u"}]},
			{"label": "A unit gains +8 ATK", "ops": [ch({"kind": "unit"}, "g", false, "Choose a unit to gain +8 ATK."), {"op": "stat", "target": "$g", "atk": 8}]}]}], true, {"hp": 8})]}
	# Chidori, Monk of Stealth.
	t[24] = {"abilities": [abil("Apply 1 Nimble to this unit, then Reveal or Infiltrate by row", [st("self", "nimble"),
		{"op": "if", "cond": {"self_front": true}, "then": [ch({"kind": "facedown", "side": "opp"}, "u", false, "Reveal one of your opponent's Spells or Traps."), rv("$u")]},
		{"op": "if", "cond": {"self_front": false}, "then": [st("self", "infiltrate")]}])]}
	# Radiant Prism.
	t[25] = {"on": [trig("summoned", [all_({"kind": "unit", "basic": true, "unprotected": true}), {"op": "destroy", "target": "$all"}])]}
	# Tag Team - C.
	t[26] = {"on": [trig("summoned", tag_team([ch({"kind": "draw", "side": "self", "cost_eq": 0}, "c", true, "Add a 0-cost card from Draw to Hand?"), {"op": "move", "target": "$c", "to": "hand"}]))]}
	# Hydra.
	t[27] = {"on": [trig("summoned", [st("self", "infiltrate")]), trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Dragon", "cost_max": 1, "not_self": true}, "u", true, "Summon a 1-cost or lower Dragon from Spent to this zone?"),
		need("u"), {"op": "summon", "target": "$u", "place": "orig", "stance": "choose"}])]}
	# Guardian of the Forest.
	t[28] = {"on": [trig("summoned", [ch({"kind": "spent", "side": "self", "race": "Beast", "cost_max": 1}, "u", true, "Summon a 1-cost or lower Beast from Spent into this column?"),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}])]}
	# The Sweeper. It transforms once it has had a Shield applied (GameCore.apply_status marks it).
	t[29] = {"on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true, "column": true, "revealed": false}, "u", true, "Reveal a Spell or Trap in this column?"), rv("$u")])],
		"abilities": [abil("Lose 1 AP: destroy a Revealed Spell or Trap", [ch({"kind": "backrow", "spell_trap": true, "revealed": true}, "u"), {"op": "destroy", "target": "$u"}], true, {"ap": 1}),
		transform_abil({"self_mark": "eternal_applied"})]}
	# Accio the Hermit.
	t[30] = {"on": [trig("summoned", [ch({"kind": "hand", "side": "self", "unit_card": true}, "h", true, "Apply 1 Retain to a unit in your Hand?"), st("$h", "retain")]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "unit_card": true, "not_self": true}, "u", true, "Move a unit from Spent to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Silver Cosmic Dragon.
	t[31] = {"on": [tributed_apply("eternal")], "abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	# Frost Wyvern.
	t[32] = {"on": [trig("summoned", [ch({"kind": "power"}, "u", true, "Destroy a Power?"), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Apply 1 Paralyse and 4 Burn to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "paralyse"), st("$u", "burn", 4)])]}
	# Fledgling Drake.
	t[33] = {"abilities": [abil("Apply 4 Burn to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "burn", 4)])]}
	# Cave Dragon.
	t[34] = {"aura": [{"to": "self", "def": 10, "cond": {"protecting": true}}]}
	# Battle Komodo. Once it has destroyed a Unit (GameCore.mark) it may Transform, as Angered Komodo (199).
	t[35] = {"on": [trig("destroyed_opp_unit", [{"op": "mark", "name": "destroyed_unit"}], "self", "destroyed a unit")],
		"abilities": [transform_abil({"self_mark": "destroyed_unit"})]}
	# Solomon, the Captain.
	t[37] = {"on": [trig("summoned", [st("self", "pierce")]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Warrior", "not_self": true}, "u", true, "Add a Warrior unit from Spent to Hand?"), {"op": "move", "target": "$u", "to": "hand"}])],
		"aura": [{"to": "self", "atk": 10, "cond": {"protecting": true}}],
		"abilities": [transform_abil({"self_lantern": true})]}
	# The Lone Warrior. `trap_immune`: EffectEngine._trap_immune_filter.
	t[38] = {"flags": ["trap_immune"], "on": [trig("summoned", [ch({"kind": "backrow", "revealed": false}, "u", true, "Reveal a Spell or Trap?"), rv("$u")])],
		"abilities": [abil("Destroy a Revealed card", [ch({"kind": "field_card", "revealed": true}, "u", false, "Destroy a Revealed card."), {"op": "destroy", "target": "$u"}])],
		"aura": [{"to": "self", "atk": {"count": {"kind": "unit", "side": "self", "adjacent": true}, "mul": -4}, "def": {"count": {"kind": "unit", "side": "self", "adjacent": true}, "mul": -4}}]}
	# Gord, Monk of Bravery. A Unit with HIGH_ATK_IMMUNE ATK or more.
	t[39] = {"flags": ["battle_immune_high_atk"]}
	# Alasdair the Inventor. Its controller's Fusion Summon while it is on the Field marks it (GameCore.mark); marked,
	# it may transform into the Invoker (15).
	t[40] = {"on": [only_if(trig("any_summoned", [{"op": "mark", "name": "fusion_summoned"}], "mine", "you Fusion Summoned"), {"event_category": "fusion"})],
		"abilities": [abil("Lose 1 AP: Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true, {"ap": 1}),
			transform_abil({"self_mark": "fusion_summoned"})]}
	# Void Basilisk. It ends Exhausted either way. Not a material: it is exhausted first, as the cost, and its zone
	# takes the Fusion Unit. A material: the cost skips it (`unless_material`), it is Tributed from the Field with its
	# own triggers, then moves from Spent to Exhaust as the Fusion Unit lands, before that Unit's On Summon.
	t[67] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 1 Debilitate to a unit in this column?"), st("$u", "debilitate")])],
		"abilities": [abil("Exhaust this unit: Fusion Summon (Field and/or Spent)", [{"op": "move", "target": "self", "to": "exhaust", "from_field": true, "unless_material": true},
			{"op": "fusion", "sources": ["field", "spent"], "self_material": true,
				"then": [{"op": "move", "target": "self", "to": "exhaust", "from_zones": ["spent"]}]}], true)]}
	# Zeph, Monk of Ancient Wisdom. It may be one of the materials itself; then nothing is left to destroy.
	t[68] = {"abilities": [abil("Fusion Summon (Field), then destroy this unit", [{"op": "fusion", "sources": ["field"],
		"then": [{"op": "destroy", "target": "self", "keep_going": true}]}], true)]}
	# Magentric.
	t[69] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Cleanse to an adjacent unit?"), st("$u", "cleanse")]), tributed_apply("cleanse")],
		"abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	# Krakeshin.
	t[70] = {"on": [trig("summoned", [st("self", "nimble", 3)]), trig("moved", [{"op": "stat", "target": "self", "atk": 6}])],
		"abilities": [abil("Apply 1 Curse and 1 Blind to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "curse"), st("$u", "blind")])]}
	# Faerie Flight. Any Unit moving Zone, either side, this one included.
	t[71] = {"on": [trig("own_unit_moved", [st("self", "medic", 4)], "any", "a unit moved zone")], "abilities": [abil("Apply 1 Nimble to a unit", [ch({"kind": "unit"}, "u"), st("$u", "nimble")])]}
	# Wukong, Monk of Agility.
	t[72] = {"aura": [{"to": "self", "def": 16, "cond": {"self_front": true}}, {"to": "self", "atk": 16, "cond": {"self_front": false}}],
		"on": [trig("summoned", [st("self", "nimble")]), trig("start_turn", [ch({"kind": "unit"}, "u", false, "Apply 1 Nimble to a unit."), st("$u", "nimble")], "own_turn", "start of turn"),
			trig("destroyed", [ch({"kind": "unit", "side": "self"}, "u", true, "Move a unit to an adjacent zone?"), need("u"), {"op": "move_unit", "target": "$u", "to": "adjacent"}])]}
	# Man's Best Friend. `warrior_guard`: EffectEngine.guard_for.
	t[73] = {"flags": ["warrior_guard"], "on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true, "column": true, "revealed": false}, "u", true, "Reveal a Spell or Trap in this column?"), rv("$u")])]}
	# Sparky.
	t[74] = {"on": [tributed_apply("rune")]}
	# Travelwarden. Any Unit moving Zone, either side.
	t[75] = {"on": [trig("own_unit_moved", [st("self", "rune")], "any", "a unit moved zone")]}
	# Runic Devourer.
	t[76] = {"on": [trig("summoned", [ch({"kind": "unit", "column": true}, "u", true, "Apply 7 Poison to a unit in this column?"), st("$u", "poison", 7)]),
		trig("any_sacrificed", [ch({"kind": "unit"}, "u", true, "A unit was sacrificed: apply 1 Rune to a unit?"), st("$u", "rune")], "any", "a unit was sacrificed")]}
	# Radablast.
	t[77] = {"on": [trig("spell_activated", [st("self", "rune")], "any", "a Spell was activated"), tributed_apply("infiltrate")]}
	# Abraxus Terrormane.
	t[78] = {"on": [trig("summoned", [st("self", "medic", 5)]),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "race": "Dragon", "not_self": true}, "u", true, "Add a Dragon unit from Spent to Hand?"), {"op": "move", "target": "$u", "to": "hand"}])],
		"abilities": [abil("Apply 1 Debilitate and 4 Poison to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "debilitate"), st("$u", "poison", 4)])]}
	# Akakaijū.
	t[79] = {"on": [trig("summoned", [ch({"kind": "unit"}, "u", true, "Apply 1 Infiltrate to a unit?"), st("$u", "infiltrate")])],
		"abilities": [abil("Add a Spell from Draw or Spent to Hand", [ch({"kind": "spent_or_draw", "side": "self", "category": ["spell"]}, "c", false, "Add a Spell from Draw or Spent to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	# Anduras, Fisherman of the Ocean Tribe.
	t[99] = {"on": [trig("summoned", [ch({"kind": "spent", "side": "self", "unit_card": true}, "u", true, "Move a unit from your Spent to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Cragg Urchin.
	t[100] = {"on": [trig("destroyed", [by_unit_st("paralyse", 2)])]}
	# Waang, Bender of Elements.
	t[102] = {"abilities": [
		abil("Change this unit's Type (Water/Fire/Earth/Lightning)", [{"op": "declare_type", "types": ["Water", "Fire", "Earth", "Lightning"], "as": "ty"}, {"op": "set_type", "target": "self", "var": "ty"}]),
		abil("Apply 1 Curse or 1 Debilitate to a unit with the same Type", [ch({"kind": "unit", "type": "$self_type"}, "u"),
			{"op": "mode", "options": [{"label": "1 Curse", "ops": [st("$u", "curse")]}, {"label": "1 Debilitate", "ops": [st("$u", "debilitate")]}]}])]}
	# Dragon Rider. Protected by a Dragon it is put in Defense stance and cannot change back
	# (EffectEngine.enforce_stance_locks).
	t[135] = {"flags": ["rider_no_attack"], "aura": [{"to": "protector_dragon", "atk": 10, "def": 10}],
		"abilities": [abil("Apply 1 Nimble to your units in this column", [all_({"kind": "unit", "side": "self", "column": true}), st("$all", "nimble")])]}
	# Mumen's Bounty.
	t[150] = {"flags": ["no_defense"], "on": [trig("summoned", [ch({"kind": "spent_or_draw", "side": "self"}, "u", true, "Move a card from Draw or Spent to the top of Draw?"), {"op": "move", "target": "$u", "to": "draw_top"}]),
		trig("tribute_or_sacrifice", [{"op": "ap", "n": 1}])]}
	# Symbiote Spawn. The chain is card data (cards.json `transforms_into`), asked at the start of its controller's
	# turn.
	t[155] = {"transform_at_start": true, "aura": [{"to": "protector", "atk": 6}]}
	# Symbiote Larva.
	t[156] = {"transform_at_start": true, "abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1},
			ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."), {"op": "move", "target": "$h", "to": "spent"}])],
		"aura": [{"to": "protector", "atk": 6}]}
	# Symbiote Siphonophore.
	t[157] = {"abilities": [abil("Draw a card", [{"op": "draw", "n": 1}])],
		"aura": [{"to": "adjacent", "atk": 6, "def": 6, "cond": {"protected": true}}]}
	# Divine Serpent - Head.
	t[158] = {"abilities": [abil("One of your opponent's units loses 4 ATK", [ch({"kind": "unit", "side": "opp"}, "u"), {"op": "stat", "target": "$u", "atk": -4}])]}
	# Divine Serpent - Body.
	t[159] = {"aura": [{"to": "adjacent", "def": 6}]}
	# Neva the Divine Mother.
	t[161] = {"flags": ["no_tribute"], "on": [trig("summoned", [st("self", "eternal")]), trig("start_turn", [st("self", "eternal")], "own_turn", "start of turn")],
		"abilities": [abil("Exhaust this unit: opponent takes 10 Damage x Shield", [{"op": "let", "as": "e", "n": {"status": "eternal", "of": "self"}},
			{"op": "move", "target": "self", "to": "exhaust", "cost": true}, hp("opp", {"value": "$e", "mul": -10})])]}
	# Diggie.
	t[162] = {"flags": ["direct_attack"], "on": [trig("destroyed", [by_unit_st("blind", 1)]),
		trig("sacrificed", [{"op": "cost_perm", "target": "self", "n": 1}])]}
	# Tritu, Heir to the Ocean Tribe. The ATK/DEF gained are the Adjacent Water Units' as it lands.
	t[176] = {"flags": ["adjacent_no_attack"], "on": [trig("summoned", [{"op": "stat", "target": "self", "atk": {"sum_atk": {"kind": "unit", "type": "Water", "adjacent": true}},
			"def": {"sum_def": {"kind": "unit", "type": "Water", "adjacent": true}}}])],
		"abilities": [abil("Add a Water unit from Draw to Hand", [ch({"kind": "draw", "side": "self", "unit_card": true, "type": "Water"}, "c", false, "Add a Water unit from Draw to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	# Solomon, the Tyrannical.
	t[181] = {"on": [trig("summoned", [{"op": "ap", "n": 1}]), trig("destroyed", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 12)])],
		"abilities": [abil("Exhaust an adjacent unit: +4 ATK", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", false, "Exhaust one of your adjacent units."),
			{"op": "move", "target": "$u", "to": "exhaust"}, {"op": "stat", "target": "self", "atk": 4}])]}
	# Fence of the Marked Claw.
	t[187] = {"abilities": [abil("Take 10 Damage: add a card from Draw to Hand", [ch({"kind": "draw", "side": "self"}, "c", false, "Add a card from Draw to Hand."), {"op": "move", "target": "$c", "to": "hand"}], true, {"hp": 10})]}
	# Divine Serpent - Tail.
	t[196] = {"abilities": [abil("Apply 1 Paralyse to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "paralyse")])]}
	# Great Leviathan, Deity of the End. The destruction is one op over both lists (`and`), so Mithral Dome (192)
	# answers it as a whole. `second_attack`: BattleOps._second_attack_ok.
	t[197] = {"flags": ["second_attack", "no_tribute"], "on": [trig("summoned", GOD_SUMMON + [all_({"kind": "backrow"}, "st"), all_({"kind": "power"}, "pw"),
			{"op": "destroy", "target": "$st", "and": "$pw"}])]}
	# Muscle of the Marked Claw. The gain follows each battle it fights as the attacker against a Unit still on the
	# Field afterwards (BattleOps._op_battle). Gains stack and last while it is on the Field.
	t[198] = {"on": [trig("summoned", [st("self", "blind"), st("self", "infiltrate")]),
		trig("start_turn", [st("self", "blind"), st("self", "infiltrate")], "own_turn", "start of turn"),
		trig("attack_not_destroyed", [{"op": "stat", "target": "self", "atk": 4}], "self", "its attack did not destroy the attacked unit")]}
	# Angered Komodo.
	t[199] = {"on": [trig("summoned", [st("self", "pierce")]), trig("destroyed_opp_unit", [{"op": "mark", "name": "destroyed_unit"}], "self", "destroyed a unit")],
		"abilities": [transform_abil({"self_mark": "destroyed_unit"})]}
	# Bloodlust Komodo.
	t[200] = {"on": [trig("summoned", [st("self", "pierce"), st("self", "infiltrate")])]}
	# Heretic of Divine Pantheon.
	t[201] = {"flags": ["no_tribute"],
		"abilities": [abil("Take 8 Damage: destroy a Power, or Retain a card in Hand", [{"op": "mode", "options": [
			{"label": "Destroy a Power", "ops": [ch({"kind": "power"}, "u", false, "Destroy a Power."), {"op": "destroy", "target": "$u"}]},
			{"label": "Apply 1 Retain to a card in Hand", "ops": [
				ch({"kind": "hand", "side": "self"}, "h", false, "Apply 1 Retain to a card in your Hand."),
				st("$h", "retain")]}]}], true, {"hp": 8})]}
	# Zadus the Disavowed.
	t[203] = {"flags": ["no_tribute"], "on": [trig("summoned", [hp("opp", -10), hp("self", 10)]), trig("destroyed", [hp("self", -10)])],
		"abilities": [abil("Apply 1 Cleanse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "cleanse")])]}
	# Auric's Disciple.
	t[207] = {"abilities": [abil("Apply 4 Medic to this unit", [st("self", "medic", 4)])]}
	# Demolitions Gremlin. One destruction of both: its controller's Units adjacent to the zone it left, and the Unit
	# that destroyed it if that is still on the Field.
	t[214] = {"on": [trig("destroyed", [{"op": "adjacent_of_orig", "as": "adj"}, all_({"kind": "unit", "in": "event.by"}, "killer"),
		{"op": "destroy", "target": "$adj", "and": "$killer"}])]}
	# Fledgling Cosmic Dragon.
	t[215] = {"on": [trig("tribute_or_sacrifice", [ch({"kind": "unit"}, "u", false, "Apply 1 Nimble to a unit."), st("$u", "nimble")])]}
	# Draconic Outcast. Doubled in place, not a new application.
	t[216] = {"abilities": [abil("Double Burn: double the Burn on a unit", [ch({"kind": "unit", "has_status": "burn"}, "u", false, "Double the Burn on a unit."),
		{"op": "double_status", "target": "$u", "s": "burn"}])]}
	# Phoenix Golem. The Type OR Race of the sacrificed Unit, as it was when it left the Field.
	t[217] = {"on": [only_if(trig("any_sacrificed", [
		ch({"kind": "draw", "side": "self", "unit_card": true, "type_or_race_of_event": true}, "c", true, "Add a unit with the same Type or Race from Draw to Hand?"),
		{"op": "move", "target": "$c", "to": "hand"}], "mine", "you sacrificed an adjacent unit"), {"event_adjacent": true})]}
	# Kingpin of the Marked Claw.
	t[218] = {"on": [trig("start_turn", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Infiltrate to an adjacent unit?"),
			st("$u", "infiltrate")], "own_turn", "start of turn")],
		"abilities": [abil("Exhaust (10 HP): exhaust a card from your opponent's Spent", [ch({"kind": "spent", "side": "opp"}, "u", false,
		"Exhaust a card from your opponent's Spent."), {"op": "move", "target": "$u", "to": "exhaust"}], true, {"hp": 10})]}
	# Underworld King.
	t[219] = {"on": [trig("summoned", [ch({"kind": "unit"}, "u", true, "Apply 8 Burn to a unit?"), st("$u", "burn", 8)])],
		"abilities": [abil("Find Power: add a Power from Draw or Spent to Hand", [ch({"kind": "spent_or_draw", "side": "self", "category": ["power"]}, "c", false,
			"Add a Power from your Draw or Spent to Hand."), {"op": "move", "target": "$c", "to": "hand"}])]}
	# Parasitic Carnivore Plant. Asked only while a Unit is not Earth. Both sides, itself included, until something
	# changes the Type again.
	t[220] = {"flags": ["battle_immune_earth"],
		"on": [trig("summoned", [{"op": "confirm", "prompt": "Change all units on the Field to Earth Type?",
				"cond": {"count": {"kind": "unit", "type_not": "Earth"}, "min": 1}},
			all_({"kind": "unit"}), {"op": "set_type", "target": "$all", "type": "Earth"}])]}
	# Reaper Crab. `battle_damage`: what the opponent took from that battle (BattleOps._op_battle), nothing when no
	# Damage was dealt.
	t[233] = {"on": [trig("summoned", [yes("Apply 1 Pierce to this unit?"), st("self", "pierce")]),
		trig("destroyed_opp_unit", [st("self", "medic", {"event_num": "battle_damage"})], "self", "destroyed an opponent's unit")]}
	# Bottomless Sinkhole. The sacrifice action only, not a Tribute.
	t[234] = {"on": [trig("summoned", [st("self", "cleanse")]),
		trig("any_sacrificed", [st("self", "medic", 2), {"op": "stat", "target": "self", "atk": 4, "def": 4}], "mine", "your unit was sacrificed")]}


## Spells.
static func _spells(t: Dictionary) -> void:
	# Delayed Gratification.
	t[41] = {"spell": [ch({"kind": "hand", "side": "self", "not_self": true}, "h", false, "Apply 1 Retain to a card in your Hand."), st("$h", "retain"), {"op": "ap", "n": 1, "next_turn": true}]}
	# Ambush.
	t[42] = {"spell": [{"op": "ambush"}]}
	# Freaky Funday.
	t[43] = {"spell": [{"op": "swap_all"}]}
	# Wings of Aurenthor.
	t[80] = {"spell": [all_({"kind": "unit"}), st("$all", "nimble")]}
	# Fog of War.
	t[81] = {"spell": [all_({"kind": "unit"}), st("$all", "blind")]}
	# Fusion Configuration.
	t[82] = {"spell": [{"op": "fusion", "sources": ["field"]}]}
	# Rune Stone.
	t[83] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")]}
	# Assassinate.
	t[84] = {"spell": [ch({"kind": "unit", "def_max": 14}, "u", false, "Destroy a unit with 14 DEF or less."), {"op": "destroy", "target": "$u"}]}
	# Into the Void. `exhaust_on_spent`: "If this Spell leaves the Field: Exhaust this Spell" (a Spell only ever
	# leaves the Field, or limbo, to Spent).
	t[101] = {"flags": ["exhaust_on_spent"], "spell": [ch({"kind": "spent", "side": "opp"}, "u", false, "Exhaust a card from your opponent's Spent."), {"op": "move", "target": "$u", "to": "exhaust"}]}
	# Earthquake. Only an Attack-stance Unit can be changed to Defence, so only those are targets, Protected ones too.
	t[104] = {"spell": [ch({"kind": "unit", "side": "opp", "stance": "atk"}, "u", false, "Change one of your opponent's units to Defence Stance."), {"op": "stance", "target": "$u"}]}
	# Equaliser. `exhaust_on_spent` as Into the Void (101).
	t[136] = {"flags": ["exhaust_on_spent"], "spell": [all_({"kind": "unit", "atk_min": 20}), {"op": "destroy", "target": "$all"}]}
	# No Hubris.
	t[138] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Cleanse to a unit."), st("$u", "cleanse"),
		ch({"kind": "unit"}, "v", false, "Apply 1 Curse to a unit."), st("$v", "curse")]}
	# Kamikaze Krew.
	t[152] = {"spell": [ch({"kind": "power"}, "u", false, "Destroy a Power."), {"op": "destroy", "target": "$u"}]}
	# Sneaky Snunday.
	t[154] = {"spell": [{"op": "reversal"}]}
	# Tyrant's Lantern. `lantern_mark` records whose Lantern affects the Unit this turn (the Transforms of 16 and 37).
	t[179] = {"spell": [ch({"kind": "unit"}, "u", false, "Apply 4 Burn to a unit; it gains +4 ATK and is Fire Type this turn."),
		st("$u", "burn", 4), {"op": "stat", "target": "$u", "atk": 4, "until": "turn"}, {"op": "type_turn", "target": "$u", "type": "Fire"},
		{"op": "lantern_mark", "target": "$u"}]}
	# Hypnotise. The empty zone on the caster's side is a lead choice, as a summon's: after the target, before the
	# cost, cancellable.
	t[180] = {"spell": [ch({"kind": "unit", "side": "opp", "atk_max": 16}, "u", false, "Take control of an opponent's unit with 16 ATK or less."),
		{"op": "pick_slot", "zone": "unit", "as": "cslot", "for": "$u"}, {"op": "take_control", "target": "$u", "slot": "$cslot"}]}
	# Street Venom. `cost_up_on_leave` (GameCore.move_to_pile): used, negated or destroyed while set alike.
	t[182] = {"flags": ["cost_up_on_leave"], "spell": [ch({"kind": "unit"}, "u", false, "Apply 1 Blind and 1 Infiltrate to a unit; it gains +10 ATK until the end of this turn."),
		st("$u", "blind"), st("$u", "infiltrate"), {"op": "stat", "target": "$u", "atk": 10, "until": "turn"}]}
	# A Great Heist. Until the end of this turn, then it returns to its owner (MatchEngine._return_to_owner).
	t[193] = {"spell": [ch({"kind": "power", "side": "opp"}, "u", false, "Take control of an opponent's Power until the end of this turn."), {"op": "take_power", "target": "$u", "until": "turn"}]}
	# Instant Gratification. `leave_hp` (GameCore.move_to_pile): used, negated or destroyed while set alike.
	t[228] = {"leave_hp": -10, "spell": [{"op": "ap", "n": 2}, {"op": "delay", "ops": [{"op": "ap", "n": -2}, {"op": "no_battle"}]}]}
	# Obsessive Gratification. It becomes Shameful Regret (232) in a free Power zone (SpecialOps._op_become_power).
	# With every Power zone taken the player picks one of their Powers to go to Spent (`replace`: a replacement, not a
	# Destroy), never a Shameful Regret already there (`keep_ids`).
	t[229] = {"spell": [{"op": "cost_turn_all", "n": -1}, {"op": "become_power", "replace": true, "keep_ids": [232]}]}
	# Contracted Sweeper.
	t[230] = {"spell": [ch({"kind": "backrow", "spell_trap": true, "not_self": true}, "u", false, "Destroy a Spell or Trap."), {"op": "destroy", "target": "$u"}]}
	# Taunt. `spell_cond` checks the second choice before the Spell can be cast.
	t[231] = {"spell_cond": {"count": {"kind": "unit", "side": "opp", "stance": "atk"}, "min": 1},
		"spell": [ch({"kind": "unit", "side": "self", "stance": "def"}, "a", false, "Choose a Defense-stance unit you control."),
			ch({"kind": "unit", "side": "opp", "stance": "atk"}, "b", false, "Choose an Attack-stance unit your opponent controls."),
			{"op": "taunt", "mine": "$a", "theirs": "$b"}]}
	# An Auspicious Premonition. SpecialOps._op_declare_name and _op_premonition.
	t[235] = {"spell": [{"op": "declare_name", "as": "nm", "prompt": "Declare a card name."}, {"op": "premonition", "var": "nm", "n": -2, "hp": -10}]}
	# Impale. No duration is stated: the loss lasts while that Unit is on the Field (as Crush, 252).
	t[251] = {"spell": [ch({"kind": "unit", "side": "opp"}, "u", false, "Your opponent's unit loses 8 ATK/DEF."), {"op": "stat", "target": "$u", "atk": -8, "def": -8}]}
	# Crush.
	t[252] = {"spell": [ch({"kind": "unit", "side": "opp", "atk_min": 20}, "u", false, "Your opponent's unit with 20 ATK or more loses 4 ATK."), {"op": "stat", "target": "$u", "atk": -4}]}


## Traps.
static func _traps(t: Dictionary) -> void:
	# Dimensional Redirect. The attacker's column is the Trap's column (column i faces column i), whatever its target,
	# a direct attack included; so is Damage Conversion's (47).
	t[45] = {"trap": {"when": "attack", "attacker_column": true, "cond": OPP_3_UNITS, "ops": [hp("opp", {"stat": "atk", "of": "event.attacker", "mul": -1})]}}
	# Sorcerer's Forcefield.
	t[46] = {"trap": {"when": "attack", "cond": OPP_3_UNITS, "ops": [all_({"kind": "unit", "side": "opp", "stance": "atk"}), {"op": "destroy", "target": "$all"}]}}
	# Dimensional Conversion.
	t[47] = {"trap": {"when": "attack", "attacker_column": true, "cond": OPP_3_UNITS, "ops": [hp("self", {"stat": "atk", "of": "event.attacker"})]}}
	# Overextend. Counted as it resolves; the loss lasts while that Unit is on the Field.
	t[48] = {"trap": {"when": "summon", "cond": OPP_3_UNITS, "ops": [
		ch({"kind": "unit", "side": "opp"}, "u", false, "Choose one of your opponent's units: it loses 4 ATK for each of their units."),
		{"op": "stat", "target": "$u", "atk": {"count": {"kind": "unit", "side": "opp"}, "mul": -4}}]}}
	# Trap Hole of Ensnarement.
	t[49] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true}), st("$all", "paralyse", 2)]}}
	# Emergency Evade.
	t[50] = {"trap": {"when": "attack", "target_column": true, "ops": [st("event.target", "eternal"), st("event.target", "paralyse")]}}
	# Defensive Rally.
	t[51] = {"trap": {"when": "attack", "target_column": true, "ops": [all_({"kind": "unit", "side": "self", "column": true}), {"op": "stat", "target": "$all", "def": 8, "until": "turn"}]}}
	# Hero Appears.
	t[52] = {"trap": {"when": "summon", "cond": {"event_atk_min": 20}, "ops": [ch({"kind": "spent", "side": "self", "unit_card": true, "cost_max": 2}, "u", false, "Summon a 2-cost or lower unit from your Spent."),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "atk"}]}}
	# Energy Capture. It answers the opponent applying a Rune or Arcane Summoning.
	t[85] = {"trap": {"when": ["rune_applied", "summon"], "arcane_summon_only": true, "ops": [ch({"kind": "unit"}, "u", false, "Apply 2 Rune to a unit."), st("$u", "rune", 2)]}}
	# Get Well Soon.
	t[86] = {"trap": {"when": "destroyed", "by_opponent": true, "ops": [ch({"kind": "unit"}, "u", false, "Apply 6 Medic to a unit."), st("$u", "medic", 6)]}}
	# Shared Fate.
	t[87] = {"trap": {"when": "card_destroyed", "by_effect": true, "ops": [ch({"kind": "field_card", "side": "opp"}, "u", false, "Destroy an opponent's card."), {"op": "destroy", "target": "$u"}]}}
	# Alexander's Arrow. Not offered while its controller has no Unit: there is no ATK to take.
	t[103] = {"trap": {"when": "summon", "cond": {"count": {"kind": "unit", "side": "self"}, "min": 1}, "ops": [{"op": "let", "as": "low", "n": {"min_atk": {"kind": "unit", "side": "self"}}}, {"op": "stat", "target": "event.card", "atk": {"value": "$low", "mul": -1}}]}}
	# Energy Dispel. It answers an On Summon effect once, in the negate window before that effect, with both choices
	# (EffectEngine._trap_eligible, `negates`); any other activation has one window. A destroyed card's effect still
	# resolves, and destroying is offered only while that card is on the Field or resolving.
	t[140] = {"flags": ["exhaust_on_spent"], "trap": {"when": "activate", "negates": true,
		"ops": [{"op": "mode", "prompt": "Choose one.", "options": [
			{"label": "Negate the activation", "ops": [{"op": "negate"}]},
			{"label": "Destroy that card", "cond": {"event_card_destroyable": true}, "ops": [{"op": "destroy", "target": "event.card"}]}]}]}}
	# Hot Stove. Only a Power's effect being activated, not the Power being played.
	t[153] = {"trap": {"when": "activate", "power_only": true, "effect_only": true, "ops": [{"op": "destroy", "target": "event.card"}, hp("opp", -4)]}}
	# Plan B. At least one card, and offered only while its controller has another card to destroy.
	t[163] = {"trap": {"when": ["activate", "attack"], "ops": [{"op": "choose", "sel": {"kind": "field_card", "side": "self", "not_self": true},
			"as": "u", "optional": false, "prompt": "Destroy any number of your cards (+10 HP each).", "n": "any", "min": 1},
		{"op": "plan_b"}], "needs_target": true}}
	# Venom Injection.
	t[164] = {"trap": {"when": "attack", "target_column": true, "ops": [st("event.target", "paralyse"), st("event.target", "debilitate"),
		{"op": "stat", "target": "event.target", "atk": 8, "def": 8, "until": "turn"}]}}
	# Saviour Appears.
	t[165] = {"trap": {"when": "summon", "cond": {"event_atk_min": 20}, "ops": [ch({"kind": "spent", "side": "self", "unit_card": true, "atk_max": 20}, "u", false, "Summon a unit with 20 ATK or less from your Spent."),
		need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "atk"}]}}
	# Counter Transmutation. The Power's cost is not paid, but its own activation limit still holds (`playable`).
	t[184] = {"trap": {"when": ["st_destroyed", "st_revealed"], "own_only": true, "cond": {"free_power_zone": true},
		"ops": [ch({"kind": "spent", "side": "self", "category": ["power"], "playable": true}, "u", false, "Activate a Power from your Spent."),
			need("u"), {"op": "put_power", "target": "$u"}]}}
	# Do Not Open Box. It answers its own destruction or Reveal while set, by an opponent's effect; the window's event
	# carries the column it was set in.
	t[191] = {"trap": {"when": ["st_destroyed", "st_revealed"], "self_destroyed": true, "self_revealed": true, "by_opponent": true,
		"ops": [ch({"kind": "spent_or_draw", "side": "self", "unit_card": true}, "u", false, "Summon a unit from your Draw or Spent into this column."),
			need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}]}}
	# Mithral Dome. EffectOps._dome_window: all of its controller's Spells, Traps and Powers survive that effect.
	t[192] = {"trap": {"when": "st_would_destroy", "ops": [{"op": "dome_shield"}]}}
	# Trap Hole of Suppression.
	t[194] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true}), st("$all", "debilitate")]}}
	# Trap Hole of Spikes.
	t[195] = {"trap": {"when": "summon", "summon_column": true, "ops": [all_({"kind": "unit", "side": "opp", "column": true, "atk_max": 10}), {"op": "destroy", "target": "$all"}]}}
	# Spirit Capture Jar. The Spirit Unit moved back is from its controller's own Exhaust to their own Extra Deck.
	t[225] = {"trap": {"when": "summon", "summon_category": "spirit", "cond": {"event_card_destroyable": true},
		"ops": [{"op": "destroy", "target": "event.card"},
			ch({"kind": "exhaust", "side": "self", "category": ["spirit"]}, "s", true, "Move a Spirit unit from your Exhaust to your Extra Deck?"),
			{"op": "move", "target": "$s", "to": "extra"}]}}
	# Spell Nullification. The negated Spell still goes to Spent and its AP is not refunded
	# (MatchEngine._op_check_negated).
	t[226] = {"trap": {"when": "activate", "spell_only": true, "negates": true, "cond": {"event_card_destroyable": true},
		"ops": [{"op": "negate"}]}}
	# Localised Fissure. The attack then resolves by the stances it finds (BattleOps._op_battle).
	t[227] = {"trap": {"when": "attack", "attacker_column": true, "ops": [ch({"kind": "unit", "column": true}, "u", false, "Change the Stance of a unit in this column."), {"op": "stance", "target": "$u"}]}}


## Powers (the Domain Tesseracts: _domain_tesseracts).
static func _powers(t: Dictionary) -> void:
	# Draw Virus.
	t[44] = {"flags": ["no_set"]}
	# Power of Normal.
	t[53] = {"aura": [{"to": "own_units", "filter": {"basic": true}, "atk": 8}]}
	# Strength in Unity.
	t[54] = {"aura": [{"to": "own_units", "atk": {"unique_races": "self", "mul": 2}}]}
	# Spy.
	t[55] = {"abilities": [abil("Take 2 Damage: Reveal a Spell or Trap, or Infiltrate your unit", [{"op": "mode", "options": [
		{"label": "Reveal a Spell or Trap", "ops": [ch({"kind": "facedown"}, "u", false, "Reveal a Spell or Trap."), rv("$u")]},
		{"label": "Apply 1 Infiltrate to your unit", "ops": [ch({"kind": "unit", "side": "self"}, "v", false, "Apply 1 Infiltrate to your unit."), st("$v", "infiltrate")]}]}], true, {"hp": 2})]}
	# Elemental Mastery. +6 per copy on top of the base 6 (BattleOps.type_bonus).
	t[88] = {"flags": ["elemental_mastery"]}
	# Fusion Laboratory.
	t[89] = {"abilities": [abil("Fusion Summon (Field)", [{"op": "fusion", "sources": ["field"]}], true)]}
	# Chains of Binding.
	t[90] = {"abilities": [abil("Take 2 Damage: apply 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "paralyse")], true, {"hp": 2})]}
	# Arcane Sanct.
	t[91] = {"on": [trig("start_turn", [ch({"kind": "unit"}, "u", true, "Apply 1 Rune to a unit?"), st("$u", "rune")], "own_turn", "start of turn")]}
	# Preservation Jar.
	t[92] = {"abilities": [abil("Apply 1 Retain to a card in your Hand", [ch({"kind": "hand", "side": "self"}, "h"), st("$h", "retain")])]}
	# Unstable Fusions.
	t[137] = {"flags": ["hand_fusion"]}
	# Magical Council.
	t[139] = {"flags": ["spells_cost_less"]}
	# Martyrdom.
	t[148] = {"abilities": [abil("Exhaust a unit you control: destroy a unit", [ch({"kind": "unit", "side": "self"}, "x", false, "Exhaust a unit you control."),
		{"op": "move", "target": "$x", "to": "exhaust"}, ch({"kind": "unit"}, "u", false, "Destroy a unit."), {"op": "destroy", "target": "$u"}])]}
	# Mark of Desire. `abyss_ap`: MatchEngine._start_turn. `no_zero_cost_plays`: GameCore.zero_cost_lock_reason.
	t[149] = {"flags": ["abyss_ap", "no_zero_cost_plays"]}
	# Saboteurs' Guild.
	t[166] = {"flags": ["traps_cost_less"]}
	# Shaman's Snunday Brew.
	t[167] = {"abilities": [abil("Heal 4 HP or your opponent takes 4 Damage", [{"op": "mode", "options": [
		{"label": "Heal 4 HP", "ops": [hp("self", 4)]}, {"label": "Opponent takes 4 Damage", "ops": [hp("opp", -4)]}]}])]}
	# Options.
	t[168] = {"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."),
		{"op": "move", "target": "$h", "to": "spent"}])]}
	# Tactical Arrangements.
	t[169] = {"abilities": [abil("Draw a card, then you can discard a card", [{"op": "draw", "n": 1},
		ch({"kind": "hand", "side": "self"}, "h", true, "Discard a card? Send it from Hand to Spent."), need("h"),
		{"op": "move", "target": "$h", "to": "spent"}])]}
	# Reinforcements. GameCore.current_cost; whatever the opponent has.
	t[178] = {"flags": ["units_cost_less_if_behind"]}
	# The Old Way. GameCore.power_play_blocked (its activation) and old_way_applies (the costs).
	t[210] = {"flags": ["old_way"]}
	# Prophecy of FATE. With 3 other copies (by id) under your control as it is played, you win.
	var three_others := {"count": {"kind": "power", "side": "self", "card_id": 211, "not_self": true}, "min": 3}
	t[211] = {"on": [only_if(trig("played", [{"op": "require", "cond": three_others}, {"op": "win_game", "reason": "fulfils the Prophecy of FATE"}],
			"self", "On Play"), three_others),
		trig("start_turn", [ch({"kind": "draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw to Hand?"),
			{"op": "move", "target": "$c", "to": "hand"}], "own_turn", "start of turn")],
		"abilities": [abil("Apply 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": [
			{"label": "1 Nimble", "ops": [st("$u", "nimble")]}, {"label": "1 Pierce", "ops": [st("$u", "pierce")]},
			{"label": "1 Infiltrate", "ops": [st("$u", "infiltrate")]}, {"label": "1 Curse", "ops": [st("$u", "curse")]}]}])]}
	# Mirror of Metamorphosis. Continuous: GameCore.looking_glass_race.
	t[212] = {"flags": ["looking_glass"], "abilities": [abil("Declare a Race: all units on the Field become it", [{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."},
		{"op": "glass_race", "var": "race"}])]}
	# Faustian Pact. The pile the Unit came from is on the event (SummonOps._op_summoned).
	t[213] = {"on": [
		only_if(trig("any_summoned", [{"op": "ap", "n": 1}, {"op": "draw", "n": 1}], "mine", "you summoned from the Extra Deck"), {"event_from": "extra"}),
		only_if(trig("any_summoned", [{"op": "destroy", "target": "self", "keep_going": true}, hp("self", -10)], "theirs",
			"your opponent summoned from the Extra Deck"), {"event_from": "extra"})]}
	# Shameful Regret. Transformation-only (229). `shameful_regret`: MatchEngine._start_turn, each copy counting.
	# `indestructible`: EffectEngine.destroy_block.
	t[232] = {"flags": ["shameful_regret", "indestructible"]}


## Fusion Units. `stat_min`: a material whose current ATK or DEF reaches it.
static func _fusions(t: Dictionary) -> void:
	# Dante. `payment` only says what the AP loss is for.
	t[36] = {"fusion": [{"race": "Warrior"}, {"type": "Fire"}], "on": [trig("summoned", [hp("self", 6)]),
		trig("destroyed", [yes("Lose 1 AP next turn to revive Dante at the start of your next turn?"),
			{"op": "ap", "n": -1, "next_turn": true, "payment": true}, {"op": "delay_revive"}])],
		"abilities": [abil("Apply 1 Cleanse or 8 Burn to a unit", [ch({"kind": "unit"}, "u"),
			{"op": "mode", "options": [{"label": "1 Cleanse", "ops": [st("$u", "cleanse")]}, {"label": "8 Burn", "ops": [st("$u", "burn", 8)]}]}])],
		"aura": [{"to": "self", "atk": {"status": "burn", "of": "self", "mul": 2}}]}
	# Razeon Storm.
	t[56] = {"fusion": [{"stat_min": 20}, {"type": "Lightning"}], "on": [trig("summoned", [all_({"kind": "facedown", "side": "opp"}), rv("$all")]),
		trig("destroyed", [all_({"kind": "facedown", "side": "self"}), rv("$all")])]}
	# Geolock Colossus. Asked only while the opponent has an Unprotected Unit.
	t[57] = {"fusion": [{"stat_min": 20}, {"type": "Earth"}],
		"on": [trig("summoned", [{"op": "confirm", "prompt": "Change the Stance of your opponent's unprotected units?",
				"cond": {"count": {"kind": "unit", "side": "opp", "unprotected": true}, "min": 1}},
			all_({"kind": "unit", "side": "opp", "unprotected": true}), {"op": "stance", "target": "$all"}])],
		"abilities": [abil("Apply 1 Infiltrate and 1 Nimble to a unit", [ch({"kind": "unit"}, "u"), st("$u", "infiltrate"), st("$u", "nimble")])]}
	# Underworld Cerberus.
	t[58] = {"fusion": [{"stat_min": 20}, {"type": "Fire"}], "on": [trig("summoned", [ch({"kind": "power"}, "u", true, "Destroy a Power?"), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."),
			{"op": "move", "target": "$h", "to": "spent"}])]}
	# Abysslord the Tidecaller.
	t[59] = {"fusion": [{"race": "Mage"}, {"type": "Water"}], "on": [trig("summoned", [ch({"kind": "backrow", "spell_trap": true}, "u", true, "Destroy a Spell or Trap?"), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Apply 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "paralyse")]), abil("Apply 1 Infiltrate to a unit", [ch({"kind": "unit"}, "u"), st("$u", "infiltrate")])]}
	# Rotmaw Risen.
	t[60] = {"fusion": [{"has_debuff": true}, {"has_buff": true}],
		"abilities": [abil("Apply 1 of any Buff to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": ANY_BUFF}]),
			abil("Apply 1 of any Debuff to a unit", [ch({"kind": "unit"}, "u"), {"op": "mode", "options": ANY_DEBUFF}])]}
	# Sanctified Paladin.
	t[61] = {"fusion": [{"stat_min": 20}, {"type": "Light"}], "on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 8 Medic to an adjacent unit?"), st("$u", "medic", 8)])],
		"abilities": [abil("Discard a unit to gain +1 AP", [ch({"kind": "hand", "side": "self", "unit_card": true}, "h", false, "Discard a unit (Hand to Spent) to gain 1 AP."),
			{"op": "move", "target": "$h", "to": "spent"}, {"op": "ap", "n": 1}])]}
	# Bastion Wyrm.
	t[93] = {"fusion": [{"stat_min": 20}, {"type": "Physical"}], "on": [trig("summoned", [st("self", "eternal")])]}
	# Mirrorflesh Construct. Its materials' combined values (SpecialOps._op_mirrorflesh).
	t[94] = {"fusion": [{"has_type": true}, {"same_type_as": 0}], "on": [trig("summoned", [{"op": "mirrorflesh"}])]}
	# Bahatia. `type_summon_lock`: GameCore.type_summon_locked.
	t[141] = {"fusion": [{"type_in": ["Dark", "Light", "Physical"]}, {"type_in": ["Dark", "Light", "Physical"]}], "flags": ["type_summon_lock"],
		"abilities": [abil("Change Type (Physical/Light/Dark)", [{"op": "declare_type", "types": ["Physical", "Light", "Dark"], "as": "ty"}, {"op": "set_type", "target": "self", "var": "ty"}])],
		"on": [trig("destroyed", [ch({"kind": "unit", "type": "$snap_type"}, "u", true, "Make a unit with the same Type lose 12 ATK/DEF?"), {"op": "stat", "target": "$u", "atk": -12, "def": -12}])]}
	# Gojirun.
	t[142] = {"fusion": [{"race": "Dragon"}, {"type": "Lightning"}], "on": [trig("summoned", [st("self", "pierce")]),
		trig("start_turn", [{"op": "stat", "target": "self", "atk": 6, "def": -6}], "own_turn", "start of turn")]}
	# Typhoon Simorgh. The switch is Freaky Funday's (43), for its controller's Units only.
	t[143] = {"fusion": [{"stat_min": 20}, {"type": "Water"}], "on": [trig("summoned", [all_({"kind": "unit", "side": "opp"}), st("$all", "blind", 2)])],
		"abilities": [abil("Apply 1 Nimble to all your units", [all_({"kind": "unit", "side": "self"}), st("$all", "nimble")]),
			abil("Switch ATK/DEF of your units until end of turn", [{"op": "swap_all", "side": "self"}])]}
	# Stone Guardian.
	t[144] = {"fusion": [{"race": "Warrior"}, {"type": "Earth"}],
		"abilities": [abil("Add an Earth unit from Draw to Hand", [ch({"kind": "draw", "side": "self", "type": "Earth", "unit_card": true}, "c", false, "Add an Earth unit from Draw to Hand."),
			{"op": "move", "target": "$c", "to": "hand"}])],
		"on": [trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 Cleanse to a unit?"), st("$u", "cleanse")])]}
	# Trigonam. The Burn is the price: the Heal follows even if a Cleanse prevents some of it.
	t[145] = {"fusion": [{"race": "Mage"}, {"type": "Fire"}], "on": [trig("summoned", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 8)])],
		"abilities": [abil("Apply 6 Burn to your units: Heal 10 HP", [all_({"kind": "unit", "side": "self"}), st("$all", "burn", 6), hp("self", 10)])]}
	# Akiramari. The +4/+4 comes only if that Unit was destroyed, and lasts while Akiramari is on the Field.
	t[146] = {"fusion": [{"category": ["basic_unit"], "has_type": true}, {"category": ["basic_unit"], "same_type_as": 0}, {"category": ["basic_unit"], "same_type_as": 0}],
		"on": [trig("summoned", [{"op": "type_from_mats"}]),
			trig("destroyed", [ch({"kind": "spent_or_draw", "side": "self", "basic": true}, "u", true, "Summon a Basic Unit from Spent or Draw to this zone?"), need("u"), {"op": "summon", "target": "$u", "place": "orig", "stance": "choose"}])],
		"abilities": [abil("Summon a Basic Unit from Draw to an adjacent zone", [ch({"kind": "draw", "side": "self", "basic": true}, "u", false, "Summon a Basic Unit from Draw to a zone adjacent to Akiramari."),
			{"op": "summon", "target": "$u", "place": "beside", "stance": "choose"}]),
			abil("Destroy an adjacent Basic Unit: +4 ATK/DEF", [ch({"kind": "unit", "side": "self", "adjacent": true, "basic": true}, "u", false, "Destroy an adjacent Basic Unit."),
				{"op": "destroy", "target": "$u"}, {"op": "require", "cond": {"var_off_field": "u"}}, {"op": "stat", "target": "self", "atk": 4, "def": 4}])]}
	# Demented Apparition. `taunt`: BattleOps.attack_targets; direct attacks are not restricted.
	t[147] = {"fusion": [{"stat_min": 20}, {"type": "Dark"}], "flags": ["taunt", "shows_when_opposed"],
		"on": [trig("summoned", [all_({"kind": "unit", "side": "opp"}), st("$all", "poison", 4), st("$all", "debilitate")]),
			trig("start_turn", [all_({"kind": "unit", "side": "opp"}), {"op": "stat", "target": "$all", "def": -8}], "own_turn", "start of turn"),
			trig("destroyed", [{"op": "confirm", "prompt": "Change the Stance of your opponent's units?", "cond": {"count": {"kind": "unit", "side": "opp"}, "min": 1}},
				all_({"kind": "unit", "side": "opp"}), {"op": "stance", "target": "$all"}])]}
	# Ultimate Dragon. Its materials' combined ATK/DEF; its Type stays none.
	t[151] = {"fusion": [{"race": "Dragon"}, {"race": "Dragon"}, {"race": "Dragon"}], "abilities": [abil("Apply 10 Burn, 4 Poison or 1 Curse to a unit", [ch({"kind": "unit"}, "u"),
		{"op": "mode", "options": [{"label": "10 Burn", "ops": [st("$u", "burn", 10)]}, {"label": "4 Poison", "ops": [st("$u", "poison", 4)]}, {"label": "1 Curse", "ops": [st("$u", "curse")]}]}])],
		"on": [trig("summoned", [{"op": "mirrorflesh", "keep_type": true}]),
			trig("destroyed", [yes("Double all Debuffs on the Field?"), {"op": "double_debuffs", "side": "any"}])]}
	# Necro, the Loathsome. A copied Debilitate suppresses its own effects too. SpecialOps._op_spread_debuffs.
	t[188] = {"fusion": [{"race": "Monster"}, {"type": "Dark"}], "on": [trig("summoned", [{"op": "copy_all_debuffs"}])],
		"abilities": [only_while(abil("Double this unit's Debuffs and give them to a unit", [ch({"kind": "unit"}, "u", false, "Choose a unit to receive this unit's doubled Debuffs."),
			{"op": "spread_debuffs", "target": "$u"}]), {"self_has_debuff": true})]}
	# Owlbear Druid. The Race change is one-shot, as Chaos Witch's (13) Type change. `same_race_no_attack`:
	# BattleOps._cannot_attack_reason.
	t[189] = {"fusion": [{"race": "Beast"}, {"type": "Physical"}], "flags": ["same_race_no_attack", "shows_when_opposed", "shows_race"],
		"abilities": [abil("Change this unit's Race: all your units become it", [{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."},
			{"op": "set_race", "target": "self", "var": "race"}, all_({"kind": "unit", "side": "self", "not_self": true}), {"op": "set_race", "target": "$all", "var": "race"}])]}
	# Snow Tiger Paladin. `snow_tiger`: GameCore.snow_tiger_active.
	t[190] = {"fusion": [{"race": "Beast"}, {"type": "Light"}], "flags": ["snow_tiger"],
		"on": [trig("summoned", [ch({"kind": "draw", "side": "self", "unit_card": true, "cost_max": 2}, "u", true, "Summon a 2-cost or lower unit from Draw into this column? It gets 1 Paralyse and 1 Debilitate."),
				need("u"), {"op": "summon", "target": "$u", "place": "column", "stance": "choose"}, st("$u", "paralyse"), st("$u", "debilitate")])]}
	# Succubus Harpie.
	t[221] = {"fusion": [{"race": "Monster"}, {"type": "Light"}], "flags": ["shows_when_opposed"],
		"on": [trig("any_sacrificed", [{"op": "ap", "n": -1, "who": "opp"}], "theirs", "your opponent sacrificed a unit"),
			trig("destroyed", [{"op": "ap", "n": -1, "next_turn": true}])],
		"abilities": [abil("Apply 1 Nimble to this unit", [st("self", "nimble")])]}


## Arcane Units.
static func _arcanes(t: Dictionary) -> void:
	# Naturewrath, Cryptid of the Forest.
	t[62] = {"on": [trig("summoned", [st("self", "curse"), st("self", "poison", 5)]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 1 Curse to a unit?"), st("$u", "curse")])],
		"abilities": [abil("Apply 1 Debilitate to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "debilitate")])]}
	# The Last Foundation. The Reveal is asked only while a Spell or Trap is on the Field. The Exhaust is mandatory
	# while its controller's Spent holds another card.
	t[63] = {"on": [trig("summoned", [{"op": "confirm", "prompt": "Reveal all Spells and Traps?", "cond": {"count": {"kind": "backrow", "spell_trap": true}, "min": 1}},
			all_({"kind": "backrow", "spell_trap": true}), rv("$all")]),
		trig("start_turn", [st("self", "eternal")], "own_turn", "start of turn"),
		trig("destroyed", [ch({"kind": "spent", "side": "self", "not_self": true}, "u", false, "Exhaust a card from your Spent."), {"op": "move", "target": "$u", "to": "exhaust"}])],
		"abilities": [abil("Switch ATK/DEF of all units until end of turn", [{"op": "swap_all"}])]}
	# Gatekeeper of the Next World. Cards in both players' Exhaust piles.
	t[64] = {"aura": [{"to": "self", "atk": {"pile": "exhaust", "who": "both", "mul": 2}, "def": {"pile": "exhaust", "who": "both", "mul": 2}}],
		"on": [trig("tribute_or_sacrifice", [ch({"kind": "exhaust", "side": "self"}, "u", true, "Move a card from Exhaust to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Null, Familiar to Roma.
	t[65] = {"on": [trig("destroyed", [ch({"kind": "unit", "has_status": "rune"}, "u", false, "Destroy a unit with a Rune."), {"op": "destroy", "target": "$u"}])],
		"abilities": [abil("Apply 1 Rune and 1 Paralyse to a unit", [ch({"kind": "unit"}, "u"), st("$u", "rune"), st("$u", "paralyse")])]}
	# Nyxthral, Cryptid of the Lake.
	t[66] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self", "adjacent": true}, "u", true, "Apply 1 Shield to an adjacent unit?"), st("$u", "eternal")])],
		"abilities": [abil("Draw a card, then discard a card", [{"op": "draw", "n": 1}, ch({"kind": "hand", "side": "self"}, "h", false, "Discard a card: send it from Hand to Spent."), {"op": "move", "target": "$h", "to": "spent"}])]}
	# Mimic.
	t[95] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "opp", "unprotected": true, "column": true}, "u", false, "Choose an opponent's unprotected unit in this column."),
		need("u"), st("$u", "paralyse", 2), {"op": "copy_stats", "from": "$u", "type": true, "race": true, "art": true}]),
		trig("destroyed", [ch({"kind": "unit"}, "u", true, "Change the Race and Type of a unit?"), need("u"),
			{"op": "declare_type", "types": CardDB.RACES, "as": "race", "prompt": "Choose a Race."}, {"op": "set_race", "target": "$u", "var": "race"},
			{"op": "declare_type", "types": CardDB.ELEMENTS, "as": "ty"}, {"op": "set_type", "target": "$u", "var": "ty"}])]}
	# Roma, Exile of The Order. The gain is continuous, for each Rune spent on its Summon (SummonOps._op_tribute,
	# `runes_used`), so Debilitate suppresses it.
	var gain := {"runes_used": "self", "mul": 8}
	t[96] = {"aura": [{"to": "self", "atk": gain, "def": gain}],
		"abilities": [abil("Paralyse and Rune this unit: destroy a unit with lower ATK", [ch({"kind": "unit", "atk_below_self": true}, "u"), st("self", "paralyse"), st("self", "rune"), {"op": "destroy", "target": "$u"}])]}
	# The Legendary Swordsman.
	t[97] = {"on": [trig("summoned", [st("self", "cleanse", 3), st("self", "infiltrate", 3)]), trig("destroyed", [ch({"kind": "unit"}, "u", true, "Apply 2 Rune to a unit?"), st("$u", "rune", 2)])],
		"aura": [{"to": "self", "atk": 20, "cond": {"hp_lower": true}}]}
	# Flame Arbrin.
	t[98] = {"on": [trig("summoned", [ch({"kind": "unit", "side": "self"}, "u", false, "Apply 8 Burn to a unit you control."), st("$u", "burn", 8)]), trig("destroyed", [by_unit_st("burn", 8)])],
		"abilities": [abil("Reveal a Spell or Trap", [ch({"kind": "facedown"}, "u"), rv("$u")])]}
	# Tyde, Councillor of The Order.
	t[172] = {"on": [trig("summoned", [ch({"kind": "hand", "side": "self"}, "c", true, "Make a card in Hand cost 1 AP less until the end of this turn?"), {"op": "cost_turn", "target": "$c", "n": -1}])],
		"abilities": [abil("Destroy a Spell or Trap", [ch({"kind": "backrow", "spell_trap": true}, "u", false, "Destroy a Spell or Trap."), {"op": "destroy", "target": "$u"}])]}
	# Boom, Councillor of The Order.
	t[175] = {"on": [trig("summoned", [ch({"kind": "unit", "has_status": "rune"}, "u", true, "Destroy a unit with a Rune?"), {"op": "destroy", "target": "$u"}]),
		trig("destroyed", [all_({"kind": "unit", "side": "self"}), {"op": "stat", "target": "$all", "def": 10}])],
		"abilities": [abil("Move a Rune", [ch({"kind": "unit", "has_status": "rune"}, "r", false, "Remove a Rune from a unit."),
			{"op": "unstatus", "target": "$r", "s": "rune", "n": 1}, ch({"kind": "unit"}, "u", false, "Apply 1 Rune to a unit."), st("$u", "rune")])]}
	# Drako, Councillor of The Order.
	t[185] = {"on": [trig("summoned", [ch({"kind": "spent_or_draw", "side": "self", "category": ["power"]}, "c", true, "Add a Power from Draw or Spent to Hand? It costs 1 AP less this turn."),
			{"op": "move", "target": "$c", "to": "hand"}, {"op": "cost_turn", "target": "$c", "n": -1}])],
		"abilities": [abil("Destroy a Power (+1 AP if it is yours)", [ch({"kind": "power"}, "u", false, "Destroy a Power. If it is yours, gain 1 AP."),
			{"op": "destroy", "target": "$u"}, {"op": "if", "cond": {"var_owned": "u"}, "then": [{"op": "ap", "n": 1}]}])]}
	# Bronze Salaman. Asked only while a Fusion Summon is possible.
	t[186] = {"on": [trig("summoned", [{"op": "fusion_possible", "sources": ["field"]}, yes("Fusion Summon using units you control?"), {"op": "fusion", "sources": ["field"]}]),
		trig("tribute_or_sacrifice", [ch({"kind": "hand", "side": "self"}, "h", true, "Apply 1 Retain to a card in your Hand?"), st("$h", "retain")])]}
	# Noble Arthur. Doubled in place: no "rune_applied" window.
	t[222] = {"on": [trig("summoned", [ch({"kind": "unit", "has_status": "rune"}, "u", true, "Double the Runes on a unit?"),
		{"op": "double_status", "target": "$u", "s": "rune"}])]}
	# Tiger Mage, Councillor of The Order. `tiger_mage`: GameCore.tiger_mage_active.
	t[223] = {"flags": ["tiger_mage"]}
	# Leah, Head Councillor of The Order.
	t[224] = {"on": [trig("summoned", [st("self", "eternal"), st("self", "pierce")])],
		"abilities": [abil("Cut Cost: permanently reduce the cost of a card in your Hand by 1 AP", [ch({"kind": "hand", "side": "self"}, "c", false,
			"Permanently reduce the cost of a card in your Hand by 1 AP."), {"op": "cost_perm", "target": "$c", "n": -1}])]}


## Spirit Units. Every one is Exhausted as it leaves the Field (EffectEngine.has_flag_raw).
static func _spirits(t: Dictionary) -> void:
	# Soul of Crashing Ocean. One each of Head (158), Body (159) and Tail (196) is chosen (cancellable) and Exhausted
	# as the cost, before it transforms.
	t[160] = {"on": [trig("summoned", soul_summon("Water"))],
		"abilities": [transform_abil({"count": {"kind": "unit", "side": "self", "card_id": 158}, "min": 1, "and": [
				{"count": {"kind": "unit", "side": "self", "card_id": 159}, "min": 1},
				{"count": {"kind": "unit", "side": "self", "card_id": 196}, "min": 1}]}, [],
			[_serpent_cost(158, "h", "Head"), _serpent_cost(159, "b", "Body"), _serpent_cost(196, "l", "Tail"),
			{"op": "move", "target": "$h", "to": "exhaust"}, {"op": "move", "target": "$b", "to": "exhaust"}, {"op": "move", "target": "$l", "to": "exhaust"}])]}
	# Grandmother Kaya. No trigger at all while the condition fails; the `if` checks again as it resolves.
	t[170] = {"on": [only_if(trig("summoned", [{"op": "if", "cond": {"opp_units_at_least_mine": true}, "then": [ch({"kind": "hand", "side": "self"}, "h", true, "Discard a card (Hand to Spent) to gain 1 AP?"),
			need("h"), {"op": "move", "target": "$h", "to": "spent"}, {"op": "ap", "n": 1}]}]), {"opp_units_at_least_mine": true}),
		trig("destroyed", [{"op": "require", "cond": {"count": {"kind": "spent", "side": "self", "not_self": true}, "min": 1}},
			yes("Take 6 Damage to add a card from Spent to Hand?"), hp("self", -6), ch({"kind": "spent", "side": "self", "not_self": true}, "u", false, "Add a card from Spent to Hand."), {"op": "move", "target": "$u", "to": "hand"}])]}
	# Flying Sandworm.
	t[171] = {"flags": ["direct_attack"], "on": [trig("start_turn", [{"op": "stat", "target": "self", "atk": 6}], "own_turn", "start of turn")]}
	# Thunderclap Dragon. Each player counts their own Units, this one included. The opponent's Damage comes first, so
	# if both would reach 0 HP its controller wins.
	t[173] = {"on": [trig("summoned", [hp("opp", {"count": {"kind": "unit", "side": "opp"}, "mul": -4}), hp("self", {"count": {"kind": "unit", "side": "self"}, "mul": -4})]), trig("destroyed", [all_({"kind": "unit", "side": "opp"}), st("$all", "paralyse")])]}
	# Cliff the Flying Bison.
	t[174] = {"on": [trig("tribute_or_sacrifice", [{"op": "ap", "n": 1}])]}
	# The Illusionist. By current cost; Extra Deck cards have no ordinary cost and never qualify.
	t[177] = {"flags": ["no_battle_damage"], "aura": [{"to": "self", "atk": 30, "cond": {"my_turn": true}}],
		"on": [trig("destroyed", [ch({"kind": "exhaust", "side": "self", "cost_max": 1}, "u", true, "Move a 1-cost or lower card from your Exhaust to Draw?"), {"op": "move", "target": "$u", "to": "draw"}])]}
	# Yamata, Apophis of the Flame. The opponent chooses, from their own Draw or Spent.
	t[183] = {"on": [trig("summoned", [st("self", "eternal", 8), st("self", "nimble", 8)]),
		trig("destroyed", [ch({"kind": "spent_or_draw", "side": "opp"}, "u", true, "Add a card from your Draw or Spent to Hand? It costs 0 AP this turn.", "opp"),
			need("u"), {"op": "move", "target": "$u", "to": "hand"}, {"op": "cost_turn", "target": "$u", "zero": true}])],
		"abilities": [abil("Apply 4 Poison to a unit in this column", [ch({"kind": "unit", "column": true}, "u"), st("$u", "poison", 4)])]}
	# Soul of Burning Revenge.
	t[202] = {"on": [trig("summoned", soul_summon("Fire"))],
		"abilities": [transform_abil({"self_status_min": {"s": "burn", "n": 16}})]}
	# Soul of Just Balance. The AP is a cost: the action needs 3 AP.
	t[204] = {"on": [trig("summoned", soul_summon("Physical"))],
		"abilities": [transform_abil({}, [], [{"op": "ap", "n": -3}], {"ap": 3})]}
	# Soul of Malevolent Destruction.
	t[205] = {"on": [trig("summoned", soul_summon("Dark"))],
		"abilities": [transform_abil({"opp_hp_more_by": 30})]}
	# Soul of Pure Creation. The Damage and the Exhaust are both the cost, paid before it transforms.
	t[206] = {"on": [trig("summoned", soul_summon("Light"))],
		"abilities": [transform_abil({"count": {"kind": "unit", "side": "self", "card_id": 207}, "min": 1}, [],
			[{"op": "choose", "sel": {"kind": "unit", "side": "self", "card_id": 207}, "as": "x", "optional": false,
				"cancellable": true, "prompt": "Choose the Auric's Disciple to Exhaust (you take 8 Damage to Transform)."},
			hp("self", -8), {"op": "move", "target": "$x", "to": "exhaust"}], {"hp": 8})]}
	# Soul of Benevolent Protection.
	t[208] = {"on": [trig("summoned", soul_summon("Earth"))],
		"abilities": [transform_abil({"opp_units_more_by": 3})]}
	# Soul of Thundering Storm. Both players' Exhaust piles together.
	t[209] = {"on": [trig("summoned", soul_summon("Lightning"))],
		"abilities": [transform_abil({"num": {"pile": "exhaust", "who": "both"}, "min": 5})]}


# ---------------------------------------------------------------- Domain Tesseract

## Domain Tesseract: each sub-effect's condition, "If you have 2 or more Units of the following Types [Races] and only
## Units of that Type [Race]" (GameCore.domain_cond_met).
const DOMAIN_MIN_UNITS := 2


## A sub-effect of a Domain Tesseract: its line's tag `key` ("WATER", "GOD": "● WATER: ..." in the card's Ongoing text),
## its condition (`by` "type" or "race", value `x`, DOMAIN_MIN_UNITS) plus what its effect needs (`extra`: "locks",
## "opp_units_min", "leave_damage", "tribute_type" / "tribute_ap").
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


## The Domain Tesseracts. Each line of their Ongoing text is a sub-effect (`domains`), active while its condition holds for
## the Power's controller (GameCore.domain_active_subs, read live); its "Once per turn" part is an ability offered only
## then. Several Tesseracts may be in play; each applies on its own.
static func _domain_tesseracts(t: Dictionary) -> void:
	var fire := domain_gated(abil("Fire: deal 6 Damage, heal 6 HP", [hp("opp", -6), hp("self", 6)]), "FIRE")
	# LIGHTNING answers a Spell cast or activated from a set zone, a Trap activated, a Power played from Hand or by an
	# effect, and a Power's ability activated ("effect_activated", which only a Power's ability counts here: a Spell's own
	# activation already fires "spell_activated").
	var lightning := []
	for ev in ["spell_activated", "trap_activated", "power_played"]:
		lightning.append(domain_gated(only_if(trig(ev, [hp("opp", -6)], "any", "your opponent activated a Spell, Trap or Power"),
			{"event_by_opp": true}), "LIGHTNING", "filter"))
	lightning.append(domain_gated(only_if(trig("effect_activated", [hp("opp", -6)], "any", "your opponent activated a Power's ability"),
		{"and": [{"event_by_opp": true}, {"event_card_category": "power"}, {"event_ability": true}]}), "LIGHTNING", "filter"))
	# LIGHT: both sides; offered while a Spell or Trap is not Revealed.
	var light := domain_gated(only_while(abil("Light: Reveal all Spells and Traps", [all_({"kind": "backrow", "spell_trap": true}), rv("$all")]),
		{"count": {"kind": "backrow", "spell_trap": true, "revealed": false}, "min": 1}), "LIGHT")
	# PHYSICAL: offered while its controller has a card in Draw or Spent.
	var physical := domain_gated(only_while(abil("Physical: move a card to the top of Draw", [
			ch({"kind": "spent_or_draw", "side": "self"}, "c", false, "Choose a card to put on top of your Draw."), {"op": "move", "target": "$c", "to": "draw_top"}]),
		{"count": {"kind": "spent_or_draw", "side": "self"}, "min": 1}), "PHYSICAL")
	# Domain Tesseract - Type. WATER stops every Summon (normal, special, Fusion, Arcane, Spirit, and a Unit's Transform):
	# GameCore.domain_lock_reason. EARTH: SummonOps._op_tribute, a Tribute, not a Sacrifice. DARK: GameCore.move_to_pile.
	t[236] = {"domains": [
		domain_sub("WATER", "type", "Water", {"locks": ["summon"], "opp_units_min": 3}),
		domain_sub("FIRE", "type", "Fire"),
		domain_sub("EARTH", "type", "Earth", {"tribute_type": "Earth", "tribute_ap": 1}),
		domain_sub("LIGHTNING", "type", "Lightning"),
		domain_sub("LIGHT", "type", "Light"),
		domain_sub("DARK", "type", "Dark", {"leave_damage": 3}),
		domain_sub("PHYSICAL", "type", "Physical"),
	], "abilities": [fire, light, physical], "on": lightning}
	var god := domain_gated(abil("God: take 10 Damage, a unit gains +10 ATK", [ch({"kind": "unit"}, "u", false, "Choose a unit to gain +10 ATK."),
		{"op": "stat", "target": "$u", "atk": 10}], true, {"hp": 10}), "GOD")
	# Domain Tesseract - Race. Its lines lock both players (GameCore.domain_lock_reason). "powers" covers playing a Power and
	# using its effect.
	t[244] = {"domains": [
		domain_sub("MAGE", "race", "Mage", {"locks": ["spells"]}),
		domain_sub("DRAGON", "race", "Dragon", {"locks": ["powers"]}),
		domain_sub("WARRIOR", "race", "Warrior", {"locks": ["traps"]}),
		domain_sub("BEAST", "race", "Beast", {"locks": ["unit_effects"]}),
		domain_sub("MONSTER", "race", "Monster", {"locks": ["tribute"]}),
		domain_sub("GOD", "race", "God"),
	], "abilities": [god]}


# ---------------------------------------------------------------- targeting of destruction

## Every choice whose cards a later op of the same op list destroys gets the selector flag "destroyable"
## (EffectEngine._matches -> destroyable_for), so it never offers a card that cannot be destroyed. Walks the whole entry
## (spell, trap, triggers, abilities, mode options, if branches).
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


## True when an op of `ops` (or nested in them) destroys the cards of variable `ref` ("$u"). Plan B's op names none: it
## destroys "$u".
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
