class_name ChangeSources
extends RefCounted
## The lines of the details pane's and the Card Details modal's change list (owner, 14 Dec 2026, #25: "if there's
## multiple applications of the same effect we should say 'Krakeshin x2 +12/+0' not list them individually", and "on
## hover we should show the effect text"). A card view's ATK / DEF changes (its "stat_items", MatchView.card_view;
## else its "stat_parts" read back) and cost changes ("cost_parts") become one entry per source card name and effect,
## the values summed and the count written after the name: "Krakeshin ×2 +12/+0", "Snow Tiger Paladin ×2 -2 AP".
## Two copies of a card applying the same effect count together; the same card's different effects (two triggers, an
## ability and an aura) or the same effect over different spans ("(this turn)", "(permanent)") stay apart. Each entry
## carries the source card's effect text, verbatim (effect_text), which the row shows on hover (Row, StatusTip).
##
##   for e in ChangeSources.entries(view):
##       box.add_child(ChangeSources.Row.new(e, 13, Gilt.MUTED))

## An ATK / DEF change read back from its stat_parts line ("Krakeshin +6/+0 (this turn)").
static var _STAT_RE := RegEx.create_from_string("^(.+?) ([+-]\\d+)/([+-]\\d+)((?: \\(.+\\))?)$")
## A cost change line (GameCore._cost_why: "Magical Council -1 AP", "Street Venom +1 AP (permanent)", "Tyde +1").
static var _COST_RE := RegEx.create_from_string("^(.+?) ([+-]\\d+)( AP)?((?: \\(.+\\))?)$")
## Card names to ids (cost lines name their source only).
static var _ids_by_name: Dictionary = {}


## The merged change entries of card view `c`, ATK / DEF ones first, in the order each source first applies:
## {"text": the line, "src": the source card's name, "id": its id (-1: unknown), "count": applications merged,
## "kind": "stat", "cost" or "line" (a line kept as written, e.g. Freaky Funday's switch), "effect": the source's
## effect text ("" when there is none to show)}.
static func entries(c: Dictionary) -> Array:
	var raw: Array = []
	if c.has("stat_items"):
		for it in c["stat_items"]:
			raw.append(_stat_entry(it) if not (it as Dictionary).has("line") else {"kind": "line", "text": String(it["line"])})
	else:
		for p in CardDetailsPanel.modifier_parts(c):
			raw.append(_parse_stat(String(p)))
	for p in c.get("cost_parts", []):
		raw.append(_parse_cost(String(p)))
	var out: Array = []
	var at := {}
	for e in raw:
		if e["kind"] == "line":
			out.append(e)
			continue
		var key := _key(e)
		if at.has(key):
			var g: Dictionary = out[at[key]]
			g["count"] = int(g["count"]) + 1
			g["atk"] = int(g["atk"]) + int(e["atk"])
			g["def"] = int(g["def"]) + int(e["def"])
			g["n"] = int(g["n"]) + int(e["n"])
		else:
			at[key] = out.size()
			out.append(e)
	var shown: Array = []
	for e in out:
		if e["kind"] != "line":
			if (e["kind"] == "stat" and int(e["atk"]) == 0 and int(e["def"]) == 0) or (e["kind"] == "cost" and int(e["n"]) == 0):
				continue   # the merged applications cancel out: no change to list
			e["text"] = _text(e)
			e["effect"] = effect_text(int(e["id"]), String(e["how"]), String(e["kind"]), int(e["one_atk"]), int(e["one_def"]), int(e["one_n"]))
		else:
			e["effect"] = ""
		shown.append(e)
	return shown


## The merged lines of card view `c` (entries' texts).
static func lines(c: Dictionary) -> Array:
	return entries(c).map(func(e): return String(e["text"]))


static func _stat_entry(it: Dictionary) -> Dictionary:
	var src := String(it.get("src", "effect"))
	var id := int(it.get("id", -1))
	if id < 0:
		id = card_id(src)
	return {"kind": "stat", "src": src, "id": id, "fx": String(it.get("fx", "")), "how": String(it.get("how", "")),
		"atk": int(it.get("atk", 0)), "def": int(it.get("def", 0)), "n": 0, "unit": "", "span": String(it.get("span", "")),
		"count": 1, "one_atk": int(it.get("atk", 0)), "one_def": int(it.get("def", 0)), "one_n": 0}


static func _parse_stat(line: String) -> Dictionary:
	var m := _STAT_RE.search(line)
	if m == null:
		return {"kind": "line", "text": line}
	return _stat_entry({"src": m.get_string(1), "atk": int(m.get_string(2)), "def": int(m.get_string(3)), "span": m.get_string(4)})


static func _parse_cost(line: String) -> Dictionary:
	var m := _COST_RE.search(line)
	if m == null:
		return {"kind": "line", "text": line}
	var src := m.get_string(1)
	var n := int(m.get_string(2))
	return {"kind": "cost", "src": src, "id": card_id(src), "fx": "", "how": "", "atk": 0, "def": 0, "n": n,
		"unit": m.get_string(3), "span": m.get_string(4), "count": 1, "one_atk": 0, "one_def": 0, "one_n": n}


## Entries merge when they share this: the kind, the source's name, its effect, the unit and the span.
static func _key(e: Dictionary) -> String:
	return "|".join([e["kind"], e["src"], e["fx"], e["unit"], e["span"]])


static func _text(e: Dictionary) -> String:
	var who := String(e["src"]) + ((" ×%d" % int(e["count"])) if int(e["count"]) > 1 else "")
	if e["kind"] == "cost":
		return "%s %+d%s%s" % [who, int(e["n"]), e["unit"], e["span"]]
	return "%s %+d/%+d%s" % [who, int(e["atk"]), int(e["def"]), e["span"]]


## The id of the card named `card_name`, or -1 ("Effect", a name no card has).
static func card_id(card_name: String) -> int:
	if _ids_by_name.is_empty():
		for df in CardDB.all():
			if not _ids_by_name.has(String(df["name"])):
				_ids_by_name[String(df["name"])] = int(df["id"])
	return int(_ids_by_name.get(card_name, -1))


## The rules sections an effect set off by `how` reads under, best first (MatchEngine.stat_mod_origin's "how";
## "aura" an aura, "ability" an activated ability, "" a played Spell, Trap or Power).
static func _timings_for(how: String) -> Array:
	match how:
		"aura":
			return [MatchView.PART_ONGOING]
		"ability":
			return [MatchView.PART_ONCE]
		"summoned":
			return [MatchView.PART_SUMMON, MatchView.PART_ACTIVATION]
		"played", "":
			return [MatchView.PART_ACTIVATION, MatchView.PART_SUMMON]
		"start_turn":
			return [MatchView.PART_START]
		"destroyed", "sacrificed", "tribute_or_sacrifice":
			return [MatchView.PART_LEAVE]
	return [MatchView.PART_ONGOING]


## The effect text of card `id` behind a change, verbatim: the rules block (CardDetailsPanel.split_timings, as the
## rules list shows it) that states it. `kind` "stat": the block naming the changed stat (ATK when `atk` is not 0,
## DEF when `def` is not 0), best with its amount, under the timing `how` points to; "cost": the block about AP or
## cost (`n` AP best). "" when the card is unknown or its text is empty.
static func effect_text(id: int, how: String, kind: String, atk: int = 0, def: int = 0, n: int = 0) -> String:
	if id < 0 or not CardDB.has(id):
		return ""
	var df := CardDB.get_def(id)
	var blocks: Array = []
	for part in MatchView.rules_parts(df):
		blocks.append_array(CardDetailsPanel.split_timings(part))
	if blocks.is_empty():
		return String(df.get("description", "")).strip_edges()
	var prefer := _timings_for(how) if kind == "stat" else []
	var best := ""
	var best_score := -1
	for b in blocks:
		var t := String(b.get("t", ""))
		var k := String(b.get("k", ""))
		var score := 0
		if kind == "cost":
			if t.contains("AP") or t.to_lower().contains("cost"):
				score += 4
			if n != 0 and RegEx.create_from_string("\\b%d ?AP\\b" % absi(n)).search(t) != null:
				score += 2
		else:
			if atk != 0 and t.contains("ATK"):
				score += 4
			if def != 0 and t.contains("DEF"):
				score += 4
			for v in [atk, def]:
				if v != 0 and RegEx.create_from_string("(?<![\\w])[+-]?%d ?(?:ATK|DEF)" % absi(v)).search(t) != null:
					score += 2
					break
		var rank := prefer.find(k)
		if rank != -1:
			score += 3 - mini(rank, 2)
		if score > best_score:
			best_score = score
			best = t
	return best.strip_edges()


## One change line (an entries() entry): a diamond and the muted line; when the entry has an effect text, hovering
## the row shows it (StatusTip.show_effect_for) with a faint wash behind the row, as the STATUSES rows do. The row
## passes the wheel and clicks on to the pane.
class Row extends PanelContainer:
	const PAD := Vector2(6, 2)
	## The entry shown (ChangeSources.entries).
	var entry: Dictionary
	var _wash: StyleBoxFlat

	func _init(p_entry: Dictionary, px: int, color: Color, gap: int = 6, wrap_text: bool = true) -> void:
		entry = p_entry
		name = "Source"
		mouse_filter = Control.MOUSE_FILTER_PASS if effect() != "" else Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wash = StyleBoxFlat.new()
		_wash.bg_color = Color(Gilt.GOLD, 0.0)
		_wash.set_corner_radius_all(3)
		_wash.anti_aliasing = true
		_wash.content_margin_left = PAD.x
		_wash.content_margin_right = PAD.x
		_wash.content_margin_top = PAD.y
		_wash.content_margin_bottom = PAD.y
		add_theme_stylebox_override("panel", _wash)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", gap)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		var d := GiltDiamond.new(6.0)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(d)
		var l := Gilt.body(String(entry.get("text", "")), px, color, wrap_text)
		l.name = "Text"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 40.0
		r.add_child(l)
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)

	## The source's effect text ("" when there is none).
	func effect() -> String:
		return String(entry.get("effect", ""))

	## Shows the effect tooltip above the row (tests call it too).
	func show_tip() -> void:
		if effect() != "":
			StatusTip.show_effect_for(self, get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size), effect())

	func _on_enter() -> void:
		if effect() == "":
			return
		_wash.bg_color = Color(Gilt.GOLD, 0.08)
		queue_redraw()
		show_tip()

	func _on_exit() -> void:
		_wash.bg_color = Color(Gilt.GOLD, 0.0)
		queue_redraw()
		StatusTip.hide_for(self)

	func _exit_tree() -> void:
		StatusTip.hide_for(self)
