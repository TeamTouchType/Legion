class_name PromptRules
extends RefCounted
## What a pending choice means to the prompt pane, worked out from its view alone (MatchView's "pending" dictionary): which
## answers decline, which one Enter gives, what an exact cost still owes, which cards it names. No nodes, no screen.

## Metas the pane's controls carry: the option a control answers, a list card that would overpay, a list's source
## header, and the answer Enter gives.
const OPTION_META := &"option"
const OVERPAY_META := &"overpay"
const SOURCE_HEAD_META := &"source_head"
const MAIN_META := &"main_answer"
## Option labels that decline a choice: always the last answers, below the accepting ones.
const DECLINE_LABELS := ["Pass", "No", "Skip"]
## The start of an option that activates a card ("Activate <card>").
const ACTIVATE_LABEL := "Activate"
## Prompt kinds whose options are a vertical list (accept first, decline last) rather than a flow.
const LIST_KINDS := ["trap_response", "confirm", "order", "transform"]
## An option label longer than this would make its button wider than the pane: such a choice lists its options one per
## row, wrapping.
const LONG_OPTION_CHARS := 18
## A card's zone -> the source it is listed under, the reading order of the sources, and the prefix of the opponent's.
const SOURCE_ZONES := {"hand": "Hand", "unit": "Field", "backrow": "Field", "power": "Field", "spent": "Spent",
	"draw": "Draw", "extra": "Extra", "exhaust": "Exhaust"}
const SOURCE_ORDER := ["Hand", "Field", "Spent", "Draw", "Extra", "Exhaust"]
const THEIR_PREFIX := "Opponent's "

static var _names_cache: Dictionary = {}
static var _status_re: RegEx
static var _status_by_name: Dictionary = {}


# ---------------------------------------------------------------- answers

## True for an option that declines the choice (Skip, Skip (no Trap can respond), Skip for the rest of this turn, No).
static func is_decline(label: String) -> bool:
	return label in DECLINE_LABELS or label.begins_with("Pass ") or label.begins_with("Skip ")


## True when one of the prompt's options declines it.
static func has_decline(pd: Dictionary) -> bool:
	for o in pd.get("options", []):
		if is_decline(String(o.get("label", ""))):
			return true
	return false


## True when an option of `pd` (declines aside) has a label longer than LONG_OPTION_CHARS.
static func has_long_option(pd: Dictionary) -> bool:
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if not is_decline(l) and l.length() > LONG_OPTION_CHARS:
			return true
	return false


## True when option `o` of my choice `pd` is its main answer, the one Enter gives: a Trap's Activate when only one Trap
## may answer (`responders`), the Yes of a yes / no (never the Sacrifice of a danger confirm), Transform, or an optional
## effect's "Activate ...". A decline never is; a choice picked on the board (`pick`) has none.
static func is_main_answer(pd: Dictionary, o: Dictionary, responders: int, pick: bool) -> bool:
	var label := String(o.get("label", ""))
	if is_decline(label):
		return false
	var kind := String(pd.get("kind", ""))
	if kind == "trap_response" and o.has("card"):
		return responders <= 1
	if pick:
		return false
	match kind:
		"confirm":
			return label == "Yes"
		"transform":
			return label == MatchEngine.TRANSFORM_YES
		"attack_target", "stance":
			return false
	return label.begins_with(ACTIVATE_LABEL)


## "atk" / "def" for a stance option label ("Attack stance", "Defense"), else "".
static func stance_of(option: String) -> String:
	var s := option.strip_edges().to_lower()
	if s.begins_with("attack"):
		return "atk"
	if s.begins_with("defen"):
		return "def"
	return ""


## True when every option of a choice is a Type name (Waang, Chaos Witch, ...): those show as Type-coloured buttons.
static func is_type_choice(pd: Dictionary) -> bool:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return false
	var opts: Array = pd.get("options", [])
	if opts.is_empty():
		return false
	for o in opts:
		var l := String(o.get("label", ""))
		if l == "No type":
			continue
		if l == "" or not UIStyle.TYPE_COLORS.has(l):
			return false
	return true


## The status an option label names on its own, by its player-facing name ("1 Burn", "Nimble"; "1 Shield" -> "eternal"),
## or "".
static func status_key_of(label: String) -> String:
	if _status_re == null:
		var words := []
		for k in CardDB.STATUS_ORDER:
			_status_by_name[CardDB.status_name(k)] = k
			words.append(CardDB.status_name(k))
		_status_re = RegEx.new()
		_status_re.compile("^(?:\\d+\\s+)?(%s)$" % "|".join(words))
	var m := _status_re.search(label.strip_edges())
	return String(_status_by_name.get(m.get_string(1), "")) if m != null else ""


## True when every option of a "mode" choice (declines aside) names a status ("1 Shield", "1 Burn"...): those show as
## status-coloured buttons with the status badge.
static func is_status_choice(pd: Dictionary) -> bool:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return false
	var any := false
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if is_decline(l):
			continue
		if status_key_of(l) == "":
			return false
		any = true
	return any


## Option index -> the card it names (a def view), when every accepting option of a "mode" choice is a card name (An
## Auspicious Premonition's "Declare a card name"); {} otherwise. An option that carries its card (the one in the
## chooser's deck, when several cards share the name) keeps it.
static func declare_cards(pd: Dictionary) -> Dictionary:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return {}
	var by_name := card_names()
	var out := {}
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if is_decline(l):
			continue
		if o.get("card") is Dictionary and not (o["card"] as Dictionary).is_empty():
			out[int(o["i"])] = o["card"]
			continue
		if not by_name.has(l):
			return {}
		out[int(o["i"])] = MatchView.def_view(int(by_name[l]))
	return out


## Card name -> id over the whole card pool (cached).
static func card_names() -> Dictionary:
	if _names_cache.is_empty():
		for df in CardDB.all():
			if not _names_cache.has(String(df["name"])):
				_names_cache[String(df["name"])] = int(df["id"])
	return _names_cache


# ---------------------------------------------------------------- costs and counts

## The exact-total payment of a material choice for picks `picks`: {"need", "paid", "remaining", "costs"} (costs: each
## pick's current cost, in pick order), or {} when the choice has no exact total. Values are the authority's current
## modified costs.
static func exact_payment(pd: Dictionary, picks: Array) -> Dictionary:
	if pd.is_empty() or not bool(pd.get("total_exact", false)) or not pd.has("total_required"):
		return {}
	var need := int(pd["total_required"])
	var costs := []
	for i in picks:
		costs.append(option_value(pd, int(i)))
	var paid := 0
	for v in costs:
		paid += int(v)
	return {"need": need, "paid": paid, "remaining": need - paid, "costs": costs}


## Current cost an option pays (its `value`, else its card's cost; never below 0).
static func option_value(pd: Dictionary, i: int) -> int:
	for o in pd.get("options", []):
		if int(o["i"]) == i:
			return maxi(int(o.get("value", o.get("card", {}).get("cost", 0))), 0)
	return 0


## Whether option `o` is offered at all in an exact-total choice: its cost must be above 0 and no more than the whole
## total (other choices offer every option).
static func payable_option(pd: Dictionary, o: Dictionary) -> bool:
	var ep := exact_payment(pd, [])
	if ep.is_empty():
		return true
	var v := option_value(pd, int(o["i"]))
	return v > 0 and v <= int(ep["need"])


## True when adding option `i` to `picks` would pay more than the exact total. A picked option never overpays (it can
## always be deselected).
static func would_overpay(pd: Dictionary, picks: Array, i: int) -> bool:
	if i in picks:
		return false
	var ep := exact_payment(pd, picks)
	if ep.is_empty():
		return false
	return option_value(pd, i) > int(ep["remaining"])


## Status line of an exact payment: what is still owed, or that it is paid exactly.
static func exact_status(ep: Dictionary) -> String:
	var need := int(ep["need"])
	var paid := int(ep["paid"])
	if paid == 0:
		return "Pay exactly %d: select materials whose costs fill the circles." % need
	if paid == need:
		return "Exact cost paid (%d of %d). Confirm to continue." % [paid, need]
	return "%d of %d paid · %d remaining." % [paid, need, need - paid]


## Status line of a multi-choice with picks `picks`: how many of how many, and the cost total when one is asked for.
static func multi_status(pd: Dictionary, picks: Array) -> String:
	var ep := exact_payment(pd, picks)
	if not ep.is_empty():
		return exact_status(ep)
	var total_txt := ""
	if pd.get("min_total", 0) > 0:
		var total := 0
		for i in picks:
			total += option_value(pd, int(i))
		total_txt = "  ·  cost total %d / %s%d" % [total, "exactly " if pd.get("total_exact", false) else "", pd["min_total"]]
	var rng := "%d" % pd["min"] if pd["min"] == pd["max"] else "%d–%d" % [pd["min"], pd["max"]]
	return "Selected %d of %s%s" % [picks.size(), rng, total_txt]


# ---------------------------------------------------------------- the question

## A title that ends with the name of the card it is about, split into [instruction, card name] ("Choose a stance for" /
## "Bastion Wyrm"); any other title is [title, ""]. The name's trailing full stop is dropped.
static func split_title(prompt: String, card_name: String) -> Array:
	var nm := card_name.strip_edges()
	if nm.length() < 3:
		return [prompt, ""]
	var at := prompt.rfind(nm)
	if at <= 0:
		return [prompt, ""]
	var tail := prompt.substr(at + nm.length()).strip_edges()
	if tail != "" and not tail in [".", ":", "?", "!"]:
		return [prompt, ""]
	var lead := prompt.substr(0, at).strip_edges()
	if lead.split(" ", false).size() < 2:
		return [prompt, ""]
	return [lead, nm + ("" if tail in ["", "."] else tail)]


## The question without the card's name, as a short question: the joining word the name hung on is dropped ("Choose a
## stance for" -> "Choose a stance").
static func short_question(lead: String) -> String:
	var t := lead.strip_edges()
	for w in [" for", " of", " to", " with", " from", " on", " by", ":"]:
		if t.ends_with(w):
			t = t.substr(0, t.length() - w.length()).strip_edges()
			break
	return t


## The pane's headline for choice `pd` about the card `card_name` ("" for none): the question without the card's name
## and without a closing full stop.
static func headline(pd: Dictionary, card_name: String) -> String:
	var parts := split_title(String(pd["prompt"]), card_name)
	return (String(parts[0]) if parts[1] == "" else short_question(parts[0])).strip_edges().trim_suffix(".")


# ---------------------------------------------------------------- the cards

## A card as the pane draws it. A card this seat may see (redaction gives it a name; an opponent's hidden card arrives
## as {"hidden": true}) is drawn face up, so my face-down Traps read as the cards they are; a hidden card stays hidden.
static func pane_view(c: Dictionary) -> Dictionary:
	if c.is_empty() or bool(c.get("hidden", false)) or not c.has("name"):
		return c
	var v := c.duplicate()
	v["face_up"] = true
	return v


## Whether a pane card of view `v` shows its details on hover: a card this seat may see.
static func can_peek(v: Dictionary) -> bool:
	return not v.is_empty() and not bool(v.get("hidden", false)) and v.has("name")


## True for a choice answered on choice tiles (a trigger row and an AnswerTile per answer): a Trap response, or effects
## reacting to an event.
static func on_tiles(pd: Dictionary) -> bool:
	return String(pd.get("kind", "")) == "trap_response" or bool(pd.get("reaction", false))


## The cards a response prompt `pd` mentions, in reading order: [{"role", "card"}] of what it responds to
## (MatchView.event_cards, already redacted for this seat), then {"role": "response"} for each card of mine that may
## respond (an "Activate" option; its option index is "i"). For effects reacting to an event (`reaction`) the responses
## are each triggered effect of an order (its option), or the card whose triggered effect asks to be used (a Yes / No:
## Yes is its option; an optional pick: no option, `passive`, the pick is made on the board), with the text it reacts
## with ("effect"). [] for any other prompt.
static func mentions_for(pd: Dictionary) -> Array:
	if pd.is_empty() or not bool(pd.get("mine", false)):
		return []
	var kind := String(pd.get("kind", ""))
	var reaction := bool(pd.get("reaction", false))
	if not (kind in ["trap_response", "transform"] or reaction):
		return []
	var out: Array = []
	for e in pd.get("mentions", []):
		out.append(e)
	if reaction:
		if kind == "order":
			for o in pd.get("options", []):
				if o.has("card"):
					out.append({"role": "response", "card": o["card"], "label": String(o["label"]), "i": int(o["i"]),
						"effect": String(o.get("effect", ""))})
		elif pd.get("reactor") is Dictionary and not (pd["reactor"] as Dictionary).is_empty():
			var e := {"role": "response", "card": pd["reactor"], "effect": String(pd.get("reactor_effect", ""))}
			for o in pd.get("options", []):
				if kind == "confirm" and not is_decline(String(o.get("label", ""))):
					e["i"] = int(o["i"])          # the Yes
					e["label"] = String(o["label"])
					break
			if not e.has("i"):
				e["passive"] = true               # an optional pick: the target is chosen on the board
			out.append(e)
		return out
	for o in pd.get("options", []):
		if o.has("card") and not is_decline(String(o.get("label", ""))):
			out.append({"role": "response", "card": o["card"], "label": String(o["label"]), "i": int(o["i"])})
	return out


## The cause entry a Trap prompt shows as its triggering card: the attacker of an attack, else the card summoned,
## activated or destroyed (the first cause the event lists); {} when there is none.
static func trap_trigger(cause: Array) -> Dictionary:
	for e in cause:
		if not String(e.get("role", "")) in ["target", "direct"]:
			return e
	return {}


## The effect text of a responding card `c` on its choice tile: its rules without the Condition (the prompt is that
## condition met) and without the "On Activation" caption; any other section keeps its caption. "" when the card has no
## effect text.
static func response_effect_text(c: Dictionary) -> String:
	var parts: Array = c.get("text_parts", [])
	var lines := []
	if parts.is_empty():
		for ln in String(c.get("text", "")).split("\n", false):
			var t := String(ln).strip_edges()
			if t.begins_with(MatchView.PART_CONDITION + ":"):
				continue
			lines.append(t.trim_prefix(MatchView.PART_ACTIVATION + ":").strip_edges())
	else:
		for p in parts:
			var k := String(p.get("k", ""))
			var t := String(p.get("t", "")).strip_edges()
			if k == MatchView.PART_CONDITION or t == "":
				continue
			lines.append(t if k == MatchView.PART_ACTIVATION else "%s: %s" % [k, t])
	return "\n".join(lines).strip_edges()


## The stats line of a Transform form: "ATK 8 · DEF 4" for a unit (its current values), else its kind line.
static func transform_stats(c: Dictionary) -> String:
	if c.has("atk") and c.has("def"):
		return "ATK %d · DEF %d" % [int(c["atk"]), int(c["def"])]
	return StatusHelp.tip_kind_line(c)


# ---------------------------------------------------------------- the card list's sources

## The source a card option of a choice comes from, as its list header ("Spent", "Draw", "Field", "Opponent's Spent"...):
## its zone, from my point of view `me`. "" for a non-card option or a card in no zone (a declared card name).
static func option_source(o: Dictionary, me: int) -> String:
	var zone := ""
	var who := me
	if o.has("ref"):
		zone = String((o["ref"] as Dictionary).get("zone", ""))
		who = int((o["ref"] as Dictionary).get("p", me))
	elif o.has("card"):
		var c: Dictionary = o["card"]
		zone = String(c.get("zone", ""))
		who = int(c.get("ctl", c.get("owner", me))) if zone in ["unit", "backrow", "power"] else int(c.get("owner", c.get("ctl", me)))
	var src := String(SOURCE_ZONES.get(zone, ""))
	if src == "":
		return ""
	return src if who == me or who < 0 else THEIR_PREFIX + src


## The list's groups, [[header, [options]], ...] in SOURCE_ORDER (mine first): a header per source when the choice `pd`
## picks from more than one (counting the cards picked on the Field or in the Hand), else one group headed "". `opts`
## are the options the list shows, kept in their order within a group.
static func well_groups(pd: Dictionary, opts: Array, me: int) -> Array:
	var all := {}
	for o in pd.get("options", []):
		var k := option_source(o, me)
		if k != "":
			all[k] = true
	var many := all.size() > 1
	var by := {}
	var order := []
	for o in opts:
		var k := option_source(o, me) if many else ""
		if not by.has(k):
			by[k] = []
			order.append(k)
		(by[k] as Array).append(o)
	order.sort_custom(func(x, y): return source_rank(x) < source_rank(y))
	return order.map(func(k): return [k, by[k]])


## The reading order of a list header (mine in SOURCE_ORDER, then the opponent's, then the rest).
static func source_rank(head: String) -> int:
	var theirs := head.begins_with(THEIR_PREFIX)
	var i := SOURCE_ORDER.find(head.trim_prefix(THEIR_PREFIX))
	return (i if i != -1 else SOURCE_ORDER.size()) + (SOURCE_ORDER.size() + 1 if theirs else 0)
