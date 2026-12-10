class_name BotSynergy
extends RefCounted
## Bot deck building (owner, 8 Dec 2026: "an oppressive bot"): what each card IS and WANTS, read from
## the card data (data/cards.json via CardDB, and the card scripts via CardScripts) so it stays right
## when the card database changes. Nothing here names a card id: every feature comes from the card's
## category, Race, Type, cost, stats, rules text and script.
##
## A profile (profile(id)) holds:
##   value      the card's worth when it is played (stats plus an effect estimate), in "stat points"
##              (a Basic unit 8/8 is about 13.6)
##   cost       its AP cost (0 for Extra Deck cards: they cost materials, not AP)
##   ap_gain    AP it gives at once when played (it can pay for another card the same turn)
##   wants_*    what it cares about in its own deck (Races, Types, Spells, Basic units, Burn ...)
##   gives      what it supplies to other cards (Runes, Burn, Nimble, Exhaust, sacrifice fodder ...)
##   fusion / rune_need / spirit_need   an Extra Deck card's material requirements
##   enabler    how well it lets the deck Fusion Summon (a script with a Fusion op)
##   answers    what kind of opponent card it punishes (for the series memory, BotDeckScore)
##   restrict   deck-building conditions it has ("no Extra Deck cards", "no 0 Cost card")

## Weight of DEF against ATK in a unit's stat value (attacking wins games; DEF only holds).
const DEF_W := 0.7
## Stats assumed for a unit printed with variable stats (null ATK / DEF): a Main Deck unit copies
## a typical unit, an Extra Deck one combines its materials.
const VAR_MAIN := 16.0
const VAR_EXTRA := 24.0
## Repeat factor of an effect that can be used every turn (On Field) or lasts (Power, Ongoing).
const REPEAT := 1.5
## Factor of an effect that only happens when the card leaves the Field.
const LEAVE := 0.6
## Factor of a Trap's effect (it needs its condition to happen).
const TRAP_RELIABILITY := 0.8
## Factor of a partially implemented card's effect.
const PARTIAL := 0.7
## Bounds of one card's effect estimate.
const EFFECT_MIN := -25.0
const EFFECT_MAX := 32.0
## Worth of a Spell, Trap or Power before its effect (it takes a play like any card).
const NONUNIT_BASE := 2.0
## A Domain Tesseract line that locks something (cannot Summon / Tribute / set or activate ...): its worth as an effect.
const DOMAIN_LOCK := 6.0

## Effect estimate per phrase: [regex, value, per_number]. With per_number the value is multiplied
## by the first number captured (e.g. "apply 4 Burn"). Values in stat points (see the class notes).
const EFFECT_RULES := [
	# Removal of the opponent's units and cards.
	# Not "If you Destroy one of your opponent's Units: ..." (a trigger, not a removal).
	["(?<!If you )Destroy (?:a|one of your opponent's|your opponent's|that) Units?\\b", 18.0, false],
	["Exhaust one of your Units to", -6.0, false],
	["Destroy all Units", 14.0, false],
	["the Unit that Destroyed this Unit", 5.0, false],
	["Destroy (?:a|that) (?:Spell or Trap|card)", 7.0, false],
	["Destroy (?:a|that) Power", 5.0, false],
	["Destroy all Spells, Traps and Powers", 9.0, false],
	["Destroy one of your opponent's cards", 10.0, false],
	["[Nn]egate the activation", 7.0, false],
	["becomes yours", 8.0, false],
	["change the Stance of", 3.0, false],
	["Change one of your opponent's Units to Defence", 3.0, false],
	# Card flow.
	["draw a card", 5.0, false],
	["discard a card", -2.0, false],
	["add (?:a|an) [^.:]*? from (?:Draw|Spent|Draw or Spent) to Hand", 6.0, false],
	["move a (?:Unit|card) from (?:Spent|Exhaust|Draw or Spent)", 2.0, false],
	["Summon (?:a|as many|this)[^.]*? from (?:Spent|Draw|Hand|Draw or Spent)", 9.0, false],
	# AP.
	["[Gg]ain \\+(\\d+) AP", 6.0, true],
	["Base AP increases by \\+(\\d+)", 22.0, true],
	["cost -(\\d+) AP", 3.0, true],
	["[Ll]ose -(\\d+) AP(?! to)", -6.0, true],
	["lose -(\\d+) AP to", -2.0, true],
	["opponent loses -(\\d+) AP", 4.0, true],
	["cannot enter Battle Phase", -8.0, false],
	# Statuses.
	["(?:apply|Apply) (\\d+ )?Paralyse", 4.0, false],
	["(?:apply|Apply) (\\d+ )?Debilitate", 3.5, false],
	["(?:apply|Apply) (\\d+ )?Curse", 2.0, false],
	["(?:apply|Apply) (\\d+ )?Blind", 1.5, false],
	["(?:apply|Apply) (\\d+) Poison", 0.8, true],
	["(?:apply|Apply) (\\d+) Burn", 0.5, true],
	["(?:apply|Apply) (\\d+ )?(?:Shield|Eternal)", 5.0, false],   # 2026-12-09: Eternal is called Shield
	["(?:apply|Apply) (\\d+ )?Pierce", 3.0, false],
	["(?:apply|Apply) (\\d+ )?Infiltrate", 2.5, false],
	["(?:apply|Apply) (\\d+ )?Cleanse", 1.5, false],
	["(?:apply|Apply) (\\d+) Medic", 0.8, true],
	["(?:apply|Apply) (\\d+ )?Nimble", 1.0, false],
	["(?:apply|Apply) (\\d+ )?Retain", 1.5, false],
	["(?:apply|Apply) (\\d+ )?Rune", 2.0, false],
	# Stats.
	["gains? \\+(\\d+) ATK/DEF", 0.6, true],
	["gains? \\+(\\d+) ATK(?!/)", 0.45, true],
	["gains? \\+(\\d+) DEF", 0.3, true],
	["loses? -(\\d+) ATK", 0.4, true],
	["lose -(\\d+) DEF", 0.3, true],
	["Your (?:Basic )?Units gain", 6.0, false],
	# HP.
	["Heal \\+?(\\d+)", 0.4, true],
	["opponent takes -(\\d+) HP Damage", 0.6, true],
	["takes Damage equal", 8.0, false],
	["Heal equal", 6.0, false],
	["\\btake -(\\d+) HP Damage", -0.3, true],
	# Attacking.
	["declare an Attack on your opponent directly", 9.0, false],
	["second Attack", 8.0, false],
	["cannot be Destroyed", 5.0, false],
	["Unaffected by", 3.0, false],
	["cannot declare an Attack", 2.0, false],
	["cannot be in Defence Stance", -2.0, false],
	["Fusion Summon", 3.0, false],
]

## Phrases that make a card care about other cards in its own deck: [regex, want key].
const WANT_RULES := [
	["(?:add a|your|If a|If your) Spells?\\b", "spell"],
	["(?:add a|your|If a|If your) (?:Spell or )?Traps?\\b", "trap"],
	["(?:add a|your|Activate a|one of your) Powers?\\b", "power"],
	["(?<!Destroy all Unprotected )(?<!Adjacent )Basic Units?", "basic"],
	["If (?:a|your|you) (?:Unit is )?Sacrific", "sacrifice"],
	["Sacrifice an Adjacent", "sacrifice"],
	["double the Burn|each Burn on", "burn"],
	["If a Unit moves Zone|If this Unit moves Zone", "nimble"],
	["each card in both players' Exhaust", "exhaust"],
	["If you Summon from the Extra Deck", "extra"],
	["0 Cost card from", "zero"],
	["Debuffs on", "debuff"],
	["Buffs on", "buff"],
]

## Phrases that supply what WANT_RULES ask for: [regex, gives key, strength].
const GIVE_RULES := [
	["(?:apply|Apply) (?:\\d+ )?Burn|Burn to", "burn", 1.0],
	["(?:apply|Apply) (?:\\d+ )?Nimble|Nimble to", "nimble", 1.0],
	["Exhaust (?:a|one|this|the|Units)", "exhaust", 1.0],
	["If this Unit is Sacrificed or Tributed", "sacrifice", 1.0],
	["(?:apply|Apply) (?:\\d+ )?(?:Paralyse|Debilitate|Curse|Blind|Poison)", "debuff", 1.0],
	["(?:apply|Apply) (?:\\d+ )?(?:Shield|Eternal|Pierce|Infiltrate|Cleanse|Medic|Nimble|Retain)", "buff", 1.0],
]

## Phrases that punish a kind of opponent card: [regex, answer key, strength]. Read with the series
## memory (BotDeckScore.opponent_profile) so the bot values answers to what it has seen.
const ANSWER_RULES := [
	["(?<!If you )Destroy (?:a|one of your opponent's|your opponent's) Units?\\b", "unit", 1.0],
	["Destroy all Units with (\\d+) ATK or more", "big", 1.0],
	["Summons a Unit with (\\d+) ATK or more", "big", 0.6],
	["cannot be Destroyed by Battle with a Unit with (\\d+) ATK or more", "big", 0.5],
	["Unit with (\\d+) ATK or more loses", "big", 0.4],     # Crush (252)
	["Destroy a Unit with (\\d+) DEF or less", "small", 1.0],
	["with (\\d+) ATK or less", "small", 0.6],
	["(?:Destroy|Reveal to) (?:a|your opponent's) Spells? (?:or|and) Traps?", "backrow", 1.0],
	["Destroy a card with Reveal", "backrow", 0.6],
	["Reveal to all Spells and Traps", "backrow", 0.6],
	["Destroy all Spells, Traps and Powers", "backrow", 0.7],
	["Destroy (?:a|that) Power|opponent's Powers", "power", 1.0],
	["If your opponent activates a Power", "power", 0.8],
	["If your opponent activates a Spell", "spell", 1.0],
	["If your opponent activates an Effect", "effects", 0.8],
	["Summons a Spirit Unit", "spirit", 1.0],
	["(?:Destroy a Unit with a|If your opponent applies) Rune", "rune", 1.0],
	["opponent has 3 or more Units|for each of your opponent's Units", "swarm", 1.0],
	["opponent's Units with the same Race", "race", 1.0],
	["opponent cannot Summon Units with the same Type", "type", 1.0],
	["Exhaust a card from your opponent's Spent", "recursion", 0.6],
	["opponent's Spells and Traps", "backrow", 0.5],
]

## Phrases that a kind of opponent card punishes (the card is worse against it): [regex, key, strength].
const FEAR_RULES := [
	["If your opponent Summons from the Extra Deck: Destroy this", "extra", 1.0],
]

static var _cache: Dictionary = {}
static var _regex: Dictionary = {}


## The profile of card `id` (see the class notes). Cached; profiles are never changed by callers.
static func profile(id: int) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var p := _build(id)
	_cache[id] = p
	return p


## Forgets every cached profile (a test that edits card data, or a reloaded database).
static func clear_cache() -> void:
	_cache.clear()


static func _re(pattern: String) -> RegEx:
	if not _regex.has(pattern):
		var r := RegEx.new()
		r.compile(pattern)
		_regex[pattern] = r
	return _regex[pattern]


## Every match of `pattern` in `text`.
static func _all(pattern: String, text: String) -> Array:
	return _re(pattern).search_all(text)


static func _build(id: int) -> Dictionary:
	var d := CardDB.get_def(id)
	var cat := String(d["category"])
	var extra := CardDB.is_extra_category(cat)
	var unit := CardDB.is_unit_category(cat)
	var tags: Array = d.get("tags", [])
	var p := {"id": id, "cat": cat, "race": String(d["race"]), "type": String(d["type"]), "unit": unit, "extra": extra,
		"basic": cat == "basic_unit", "cost": 0, "ap_gain": 0, "wants_race": {}, "wants_type": {}, "wants": {}, "gives": {},
		"names": [], "fusion": [], "rune_need": 0, "spirit_need": 0, "enabler": 0.0, "hand_fusion": false,
		"answers": {}, "fears": {}, "restrict": "", "anti_basic": false, "atk": 0.0, "def": 0.0}
	if not extra and d["cost"] != null:
		p["cost"] = int(d["cost"])
	if unit:
		var var_stats := VAR_EXTRA if extra else VAR_MAIN
		p["atk"] = float(d["atk"]) if d["atk"] != null else var_stats
		p["def"] = float(d["def"]) if d["def"] != null else var_stats
	var summon := String(d.get("on_summon", ""))
	var field := String(d.get("on_field", ""))
	var leave := String(d.get("on_destruction", ""))
	var start := String(d.get("start_turn", ""))
	var cond := String(d.get("condition", ""))
	var all_text := " ".join([cond, summon, field, start, leave])
	# The effect estimate: an On Field / Power / Ongoing effect works every turn, a leave effect maybe once.
	var eff := 0.0
	if cat == "trap":
		eff = _effect(summon) * TRAP_RELIABILITY
	else:
		eff = _effect(summon) + REPEAT * _effect(field) + LEAVE * _effect(leave)
		if field == "" and start != "":
			eff += REPEAT * _effect(start)
	var status := CardScripts.support_status(id)
	if status == "partial":
		eff *= PARTIAL
	p["effect"] = clampf(eff, EFFECT_MIN, EFFECT_MAX)
	# 2026-12-10 (b): a Domain Tesseract (236 Type, 244 Race) lists one effect per Type / Race ("● FIRE: ...") and only
	# the line of the Type (Race) its controller's whole board shares is active: worth its best line, every turn,
	# scaled by how one-Type (one-Race) the deck is (BotDeckScore._synergy, want "mono_type" / "mono_race").
	var doms: Array = CardScripts.get_entry(id).get("domains", [])
	if not doms.is_empty():
		var best := 0.0
		for line in field.split("\n"):
			if line.begins_with("● "):
				best = maxf(best, _effect(line) + (DOMAIN_LOCK if line.contains("cannot") else 0.0))
		p["effect"] = clampf(REPEAT * best, EFFECT_MIN, EFFECT_MAX)
		field = ""                        # its line's Types / Races are not wants; the mono share is
		all_text = cond
		p["wants"]["mono_type" if (doms[0] as Dictionary).has("type") else "mono_race"] = 1.0
	if unit:
		p["value"] = p["atk"] + DEF_W * p["def"] + p["effect"]
	else:
		p["value"] = NONUNIT_BASE + p["effect"]
	# AP gained at once when played (it pays for another card this turn); "at the start of your next
	# turn" gains are only part of the effect estimate.
	for m: RegExMatch in _all("[Gg]ain \\+(\\d+) AP", summon):
		var before := summon.substr(0, m.get_start())
		if not before.contains("next turn") and not before.begins_with("If"):
			p["ap_gain"] += int(m.get_string(1))
	# What the card cares about in its own deck.
	var races_re := "\\b(%s)s? Units?\\b" % "|".join(CardDB.RACES)
	var types_re := "\\b(%s) Units?\\b" % "|".join(CardDB.ELEMENTS)
	for m: RegExMatch in _all(races_re, all_text):
		p["wants_race"][m.get_string(1)] = 1.0
	for m: RegExMatch in _all(types_re, all_text):
		p["wants_type"][m.get_string(1)] = 1.0
	for rule in WANT_RULES:
		if not _all(rule[0], all_text).is_empty():
			p["wants"][rule[1]] = 1.0
	for rule in GIVE_RULES:
		var n := _all(rule[0], summon + " " + field + " " + leave).size()
		if n > 0:
			p["gives"][rule[1]] = float(rule[2])
	if tags.has("Exhaust Zone") or cat == "spirit":
		p["gives"]["exhaust"] = 1.0
	if p["basic"] or (unit and not extra and int(p["cost"]) <= 1):
		p["gives"]["fodder"] = 1.0        # cheap enough to sacrifice for AP, or to Tribute
	# Named cards ('Tyrant's Lantern', 'Divine Serpent - Head' ...).
	for m: RegExMatch in _all("'([^']+)'", all_text):
		var ref := _id_by_name(m.get_string(1))
		if ref != -1 and ref != id:
			p["names"].append(ref)
	# Runes: what it gives, what it needs.
	var rune_give := 0.0
	for m: RegExMatch in _all("(?:apply|Apply) (\\d+ )?Runes?\\b", summon + " " + field + " " + start + " " + leave):
		var n2 := 1.0 if m.get_string(1).strip_edges() == "" else float(m.get_string(1).strip_edges())
		rune_give += n2
	if not _all("double the Rune|apply Rune equal", all_text).is_empty():
		rune_give += 1.0
	if rune_give > 0.0:
		# A repeatable source (On Field, a Power) is worth more than a one-off.
		var repeat := field.contains("Rune") or start.contains("Rune") or cat == "power"
		p["gives"]["rune"] = rune_give * (1.6 if repeat else 1.0) * (0.6 if cat == "trap" else 1.0)
	if cat == "arcane":
		p["rune_need"] = int(d["cost"]) if d["cost"] != null else 1
	if cat == "spirit":
		p["spirit_need"] = int(d["cost"]) if d["cost"] != null else 1
	# Fusion: requirements from the script, enablers from any Fusion op in the script.
	var entry := CardScripts.get_entry(id)
	if cat == "fusion":
		p["fusion"] = entry.get("fusion", [])
	var js := JSON.stringify(entry)
	if js.contains("\"op\":\"fusion\""):
		# A unit or Power can Fusion Summon every turn; a Spell once.
		p["enabler"] = 1.0 if cat == "spell" or cat == "trap" else 1.6
	if js.contains("hand_fusion"):
		p["hand_fusion"] = true
	# Deck-building conditions.
	if not _all("only activate this \\w+ if your Extra Deck does not contain", cond).is_empty():
		p["restrict"] = "no_extra"
	elif not _all("only activate this \\w+ if your Deck does not contain a 0 Cost|You cannot play 0 Cost cards", cond + " " + field).is_empty():
		p["restrict"] = "no_zero"     # 2026-12-10: Mark of Desire's Ongoing (was its activation condition)
	if not _all("Destroy all Unprotected Basic Units", all_text).is_empty():
		p["anti_basic"] = true
	for rule in ANSWER_RULES:
		if not _all(rule[0], all_text).is_empty():
			p["answers"][rule[1]] = float(p["answers"].get(rule[1], 0.0)) + float(rule[2])
	for rule in FEAR_RULES:
		if not _all(rule[0], all_text).is_empty():
			p["fears"][rule[1]] = float(rule[2])
	return p


## Effect estimate of one rules-text field (EFFECT_RULES).
static func _effect(text: String) -> float:
	if text == "":
		return 0.0
	var v := 0.0
	for rule in EFFECT_RULES:
		for m: RegExMatch in _all(rule[0], text):
			var w := float(rule[1])
			if rule[2]:
				var num := m.get_string(1).strip_edges()
				w *= float(num) if num.is_valid_int() else 1.0
			v += w
	return v


static var _names: Dictionary = {}


## The id of the collectible card named `card_name`, or -1.
static func _id_by_name(card_name: String) -> int:
	if _names.is_empty():
		for d in CardDB.all():
			_names[String(d["name"])] = int(d["id"])
	return int(_names.get(card_name, -1))


## True when unit card `id` (a Field material as printed) meets fusion requirement `req`
## (CardScripts "fusion" entries: race, type, stat_min, category, type_in, has_type ...). Buff / debuff
## requirements depend on the game, so they count as met by any unit (BotDeckScore discounts them).
static func meets(id: int, req: Dictionary) -> bool:
	var p := profile(id)
	if not p["unit"]:
		return false
	for k in req:
		var v = req[k]
		match String(k):
			"race":
				if p["race"] != String(v):
					return false
			"type":
				if p["type"] != String(v):
					return false
			"category":
				if not (p["cat"] in v):
					return false
			"atk_min":
				if p["atk"] < float(v):
					return false
			"def_min":
				if p["def"] < float(v):
					return false
			"stat_min":
				if p["atk"] < float(v) and p["def"] < float(v):
					return false
			"type_in":
				if not (p["type"] in v):
					return false
			"has_type", "same_type_as":
				if p["type"] == "":
					return false
	return true
