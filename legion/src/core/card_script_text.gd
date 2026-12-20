class_name CardScriptText
extends RefCounted
## The short texts made from a card's script: the button label of an activated ability, and what a list of effect steps
## does, in a few words. The full rules text is data (data/cards.json, MatchView.rules_text).

## Button labels of activated abilities, by the full label (CardScripts `abilities`), at most 18 characters. The full
## label stays in the card details. A label not listed gets a derived form (short_label).
const SHORT_LABELS := {
	"Lose 1 AP: summon a unit with 20 ATK or less from your Spent in this column": "Revive (1 AP)",
	"Change this unit's Type: all Mage units become it": "Change Type",
	"Exhaust this unit: opponent takes 10 Damage x Shield": "Shield Strike",
	"Apply 1 Paralyse and 4 Burn to a unit in this column": "Paralyse + Burn",
	"Apply 4 Burn to a unit in this column": "Apply Burn",
	"Exhaust this unit: Fusion Summon (Field and/or Spent)": "Fusion (Exhaust)",
	"Fusion Summon (Field), then destroy this unit": "Fusion (Destroy)",
	"Fusion Summon (Field)": "Fusion Summon",
	"Lose 1 AP: Fusion Summon (Field)": "Fusion (1 AP)",
	"Apply 4 Poison to a unit in this column": "Apply Poison",
	"Apply 1 Infiltrate to a unit": "Apply Infiltrate",
	"Change this unit's Type (Water/Fire/Earth/Lightning)": "Change Type",
	"Apply 1 Paralyse to a unit in this column": "Apply Paralyse",
	"Apply 1 Paralyse to a unit": "Apply Paralyse",
	"Apply 1 Retain to a card in your Hand": "Apply Retain",
	"Exhaust a unit you control: destroy a unit": "Exhaust & Destroy",
	"Heal 4 HP or your opponent takes 4 Damage": "Heal or Drain",
	"Apply 1 Infiltrate and 1 Nimble to a unit": "Infiltrate, Nimble",
	"Discard a unit to gain +1 AP": "Discard for AP",
	"Switch ATK/DEF of all units until end of turn": "Switch ATK/DEF",
	"Summon a Basic Unit from Draw to an adjacent zone": "Call Basic Unit",
	"Change this unit's Race: all your units become it": "Change Race",
	"Change Type (Physical/Light/Dark)": "Change Type",
	"Apply 1 Nimble to all your units": "Nimble All",
	"Apply 10 Burn, 4 Poison or 1 Curse to a unit": "Afflict",
	"Reveal a Spell or Trap": "Reveal",
	"Apply 1 Debilitate to a unit in this column": "Apply Debilitate",
	"Draw a card, then discard a card": "Draw & Discard",
	"Destroy a Power (+1 AP if it is yours)": "Break Power",
	"Double this unit's Debuffs and give them to a unit": "Spread Debuffs",
	"Transform this unit": "Transform",
	"Take 6 Damage: move a Rune": "Move Rune (6 HP)",
	"Apply 1 of any Buff to a unit": "Any Buff",
	"Apply 1 of any Debuff to a unit": "Any Debuff",
	"Take 10 Damage: add a card from Draw to Hand": "Search (10 HP)",
	"Draw a card": "Draw",
	"Destroy a Revealed card": "Break Revealed",
	"Add a Water unit from Draw to Hand": "Find Water Unit",
	"Take 2 Damage: apply 1 Paralyse to a unit": "Paralyse (2 HP)",
	"Apply 4 Medic to this unit": "Gain Medic",
	"Apply 1 Cleanse to a unit": "Apply Cleanse",
	"Lose 1 AP: destroy a Revealed Spell or Trap": "Break Spell/Trap",
	"One of your opponent's units loses 4 ATK": "Weaken Foe",
	"Apply 1 Curse or 1 Debilitate to a unit with the same Type": "Curse/Debilitate",
	"Apply 1 Debilitate and 4 Poison to a unit in this column": "Debilitate, Poison",
	"Add a Spell from Draw or Spent to Hand": "Find Spell",
	"Apply 1 Cleanse or 8 Burn to a unit": "Cleanse or Burn",
	"Take 8 Damage: destroy a Spell or Trap, or a unit gains +8 ATK": "Blood Price",
	"Paralyse and Rune this unit: destroy a unit with lower ATK": "Execute",
	"Destroy an adjacent Basic Unit: +4 ATK/DEF": "Consume Basic",
	"Apply 1 Curse and 1 Blind to a unit in this column": "Curse + Blind",
	"Exhaust an adjacent unit: +4 ATK": "Exhaust & Empower",
	"Take 8 Damage: destroy a Power, or Retain a card in Hand": "Power or Retain",
	"Destroy a Spell or Trap": "Break Spell/Trap",
	"Move a Rune": "Move Rune",
	"Apply 1 Curse to a unit in this column": "Apply Curse",
	"Apply 1 Nimble to this unit, then Reveal or Infiltrate by row": "Nimble Strike",
	"Apply 1 Nimble to your units in this column": "Nimble Column",
	"Take 2 Damage: Reveal a Spell or Trap, or Infiltrate your unit": "Spy (2 HP)",
	"Apply 6 Burn to your units: Heal 10 HP": "Burn for Heal",
	"Apply 1 Rune and 1 Paralyse to a unit": "Rune + Paralyse",
	"Apply 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse to a unit": "Apply a Status",
	"Lose 1 AP: apply 2 Rune to this unit": "Gain Rune (1 AP)",
	"Add an Earth unit from Draw to Hand": "Find Earth Unit",
	"Fire: deal 6 Damage, heal 6 HP": "Fire Drain",
	"Light: Reveal all Spells and Traps": "Reveal All",
	"Physical: move a card to the top of Draw": "Top of Draw",
	"God: take 10 Damage, a unit gains +10 ATK": "Empower (10 HP)",
}


## The button label of the ability labelled `label`: its entry in SHORT_LABELS, else "Apply <Status>" for "Apply <n>
## <Status> to ...", else the label itself when it fits, else its part before the colon, cut to 18 characters.
static func short_label(label: String) -> String:
	if SHORT_LABELS.has(label):
		return SHORT_LABELS[label]
	var m := RegEx.create_from_string("^Apply [0-9]+ ([A-Za-z]+) to ").search(label)
	if m != null:
		return "Apply " + m.get_string(1)
	if label.length() <= 18:
		return label
	var head := label.split(":")[0]
	return head if head.length() <= 18 else head.substr(0, 17) + "…"


## A short summary of what effect steps `ops` do, for choices that list effects (the trigger order buttons read
## "Travelwarden (Add 1 Rune)", not what set the trigger off): the first two effects that say something ("Add 4 Medic",
## "Draw 1", "Destroy", "Gain 1 AP", "+8 ATK", "Summon"), joined by ", "; "" when none does (the caller falls back to
## the trigger's own text).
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
