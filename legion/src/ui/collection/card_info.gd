class_name CardInfo
extends VBoxContainer
## The information column of the Card Details modal (card-details.png): tags, the ATK / DEF boxes with
## their base, MODIFIERS (a live unit's stat changes), RULES (the card's sections, wording verbatim, one
## block per effect), extra activated abilities, and in a match the card's STATUSES and Rune counters.
## The owner adds the transformation line after it. Display only: renders the card view it is given.
##
##   var info := CardInfo.new()
##   info.show_card(view)
##   info.all_text()   # tests

## Owner D6 (7 Dec 2026): bigger Race / Type / Category tags (13 px label, 24 px pill before) and smaller ATK / DEF
## boxes (the big 72 px box with a 32 px value before: now the regular 56 px one) with a Cost box beside them,
## which takes the cost off the tag row. A Spell, Trap or Power shows its Cost box alone (a third of the row).
const TAG_PX := 17
const TAG_H := 32.0

## Section ids in build order (tests): "tags", "stats" (a unit) or "cost" (anything else with a cost),
## "modifiers", "rules", "abilities", "statuses".
var sections: Array[String] = []
## Body text size of the rules (card details 17, the narrow side panel 14).
var rules_px := 17.0
var _name := ""
var _stat_boxes: Array = []


func _init(p_rules_px: float = 17.0) -> void:
	rules_px = p_rules_px
	add_theme_constant_override("separation", 20)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Renders card view `c` ({} clears it).
func show_card(c: Dictionary) -> void:
	_reset()
	if c.is_empty():
		return
	_name = String(c.get("name", ""))
	sections.append("tags")
	var cost := CardDetailsPanel.cost_box_info(c)
	add_child(_tags(c, not cost.is_empty()))
	if CardDetailsPanel.is_unit_view(c):
		_build_stats(c)
	elif not cost.is_empty():
		_build_cost_only(cost)
		_build_modifiers(c)
	_build_rules(c)
	if not c.get("abilities", []).is_empty():
		_build_abilities(c)
	_build_statuses(c)


func _reset() -> void:
	sections.clear()
	_stat_boxes.clear()
	_name = ""
	# Removed now, deleted at the end of the frame: an immediate free() destroys a child whose code may still be running
	# (its signal led here), and its Array members then read as null, the crash of 6 and 11 Dec 2026.
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()


## The card's tag row (CollectionUi.tags) at TAG_PX / TAG_H; without its cost tag when `drop_cost` (the Cost
## box shows the cost). Owner, 9 Dec 2026: the category tag (the first) carries the category's own icon
## (CardIcons.category), as the Race and Type tags carry theirs.
static func _tags(c: Dictionary, drop_cost: bool) -> HFlowContainer:
	var row := CollectionUi.tags(c, true)
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	if row.get_child_count() > 0:
		var cat_tag := row.get_child(0) as GiltTag
		cat_tag.name = "CategoryTag"
		cat_tag.icon_texture = CardIcons.category(String(c.get("category", "")) if c.get("category") != null else "")
	for t in row.get_children():
		if drop_cost and (t as GiltTag).icon_name == "gem":
			row.remove_child(t)
			t.free()
		else:
			(t as GiltTag).set_size_px(TAG_PX, TAG_H)
	return row


## The Cost box (CardDetailsPanel.cost_box_info `info`): a CardStatBox reading "COST" (an Extra Deck unit's
## "MATERIAL", owner 10 Dec 2026 (b)) with the cost gem of the card's cost kind and the number inside it in the
## card's ink (owner, 8 Dec 2026: as on the card); a live cost off its printed one shows its base and the number
## reads green when cheaper, red when dearer.
static func cost_box(info: Dictionary) -> CardStatBox:
	var box := CardStatBox.new(String(info.get("caption", CardDetailsPanel.COST_CAPTION)))
	box.name = "CostBox"
	box.glyph = info["glyph"]
	box.tint = info["ink"]
	box.value_in_glyph = true
	box.outline_changed = info["kind"] != "arcane"   # as on the card: no outline on Arcane's stone
	box.lower_is_better = true
	box.show_base = info["changed"]
	box.set_values(info["value"], info["base"])
	return box


func _stats_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Stats"
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	return row


## A Spell, Trap or Power's Cost box alone, as wide as a unit's (a third of the row).
func _build_cost_only(info: Dictionary) -> void:
	sections.append("cost")
	var row := _stats_row()
	var box := cost_box(info)
	row.add_child(box)
	_stat_boxes.append(box)
	for i in 2:
		var gap := Control.new()
		gap.custom_minimum_size.x = box.custom_minimum_size.x
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)


func _build_stats(c: Dictionary) -> void:
	sections.append("stats")
	var row := _stats_row()
	for st in ["atk", "def"]:
		var box := CardStatBox.new(st.to_upper())
		var printed = c.get("printed_" + st)
		var set_base = c.get("base_" + st)
		var base = set_base if set_base != null else printed
		box.show_base = shows_base(c, st)
		box.set_values(c.get(st), base)
		row.add_child(box)
		_stat_boxes.append(box)
	var cost := CardDetailsPanel.cost_box_info(c)
	if not cost.is_empty():
		var cb := cost_box(cost)
		row.add_child(cb)
		_stat_boxes.append(cb)
	var cu = c.get("controlled_until", -1)
	if c.get("zone", "") == "unit" and cu != null and int(cu) != -1:
		var t := GiltTag.new("Controlled until end of turn %d" % int(cu), "lock", Gilt.BAD)
		t.label_color = Color("f08a7a")
		add_child(t)
	_build_modifiers(c)


## The Modifiers section of card view `c`: its ATK / DEF and cost changes by source (CardDetailsPanel.change_parts);
## none when nothing changed it.
func _build_modifiers(c: Dictionary) -> void:
	var parts := CardDetailsPanel.change_parts(c)
	if not parts.is_empty():
		sections.append("modifiers")
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(GiltSection.new("Modifiers"))
		for p in parts:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 8)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var d := GiltDiamond.new(6.0)
			d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(d)
			r.add_child(Gilt.body(String(p), 15, Gilt.MUTED))
			v.add_child(r)
		add_child(v)


## Owner G7 (7 Dec 2026): whether the ATK / DEF box of `stat` ("atk" / "def") shows its base line. Only a
## live card of a game (an instance uid) whose current value differs from its base (the base an effect set,
## else the printed stat) does; outside a game (collection, deck builder, rewards, draft, log definitions) the
## stats are the base, so no line repeats them.
static func shows_base(c: Dictionary, stat: String) -> bool:
	if int(c.get("uid", -1)) < 0:
		return false
	return CardDetailsPanel.stat_changed(c.get(stat), c.get("printed_" + stat), c.get("base_" + stat))


func _build_rules(c: Dictionary) -> void:
	var secs := CollectionUi.rule_sections(c)
	if secs.is_empty():
		return
	sections.append("rules")
	var v := VBoxContainer.new()
	v.name = "Rules"
	v.add_theme_constant_override("separation", 16)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(GiltSection.new("Rules"))
	v.add_child(GiltRulesBlock.new(secs, rules_px))
	add_child(v)


## Activated abilities the rules text does not already state (as the match details do): a block per
## ability, titled Once Per Turn (or Activate) with its cost.
func _build_abilities(c: Dictionary) -> void:
	var once_stated := false
	for p in c.get("text_parts", []):
		if String(p.get("k", "")) == MatchView.PART_ONCE:
			once_stated = true
	var rules := String(c.get("text", "")).to_lower()
	var extra: Array = []
	for a in c["abilities"]:
		if a.get("opt", false) and once_stated:
			continue
		if not _mentioned(rules, String(a.get("label", ""))):
			extra.append(a)
	if extra.is_empty():
		return
	sections.append("abilities")
	var secs: Array = []
	for a in extra:
		var cap := MatchView.PART_ONCE if a.get("opt", false) else "Activate"
		var costs := []
		if int(a.get("ap", 0)) > 0:
			costs.append("%d AP" % int(a["ap"]))
		if int(a.get("hp", 0)) > 0:
			costs.append("%d HP" % int(a["hp"]))
		if not costs.is_empty():
			cap += " · " + ", ".join(costs)
		secs.append({"title": cap, "text": String(a.get("label", ""))})
	add_child(GiltRulesBlock.new(secs, rules_px))


static func _mentioned(rules: String, label: String) -> bool:
	var hit := 0
	var long_words := 0
	for w in label.to_lower().replace(":", " ").replace(",", " ").replace("/", " ").replace("(", " ").replace(")", " ").split(" ", false):
		if w.length() > 3:
			long_words += 1
			if rules.contains(w):
				hit += 1
	return long_words > 0 and float(hit) / float(long_words) >= 0.6


## A live card's Rune counters and statuses: the badge the card shows, "Burn ×2" in the status colour,
## Buff / Debuff, and what it does.
func _build_statuses(c: Dictionary) -> void:
	var rows: Array = []   # [name, count, kind, help, key]
	if int(c.get("runes", 0)) > 0:
		rows.append(["Rune", int(c["runes"]), "counter", CardDB.STATUS_HELP["rune"], "rune"])
	var st: Dictionary = c.get("statuses", {})
	for s in CardDB.STATUS_ORDER:
		var n: int = int(st.get(s, 0))
		if n > 0:
			rows.append([CardDB.status_name(s), n, "buff" if CardDB.is_buff(s) else "debuff", CardDB.STATUS_HELP.get(s, ""), s])
	if rows.is_empty():
		return
	sections.append("statuses")
	var v := VBoxContainer.new()
	v.name = "Statuses"
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(GiltSection.new("Statuses"))
	for r in rows:
		var kind: String = r[2]
		var col: Color = CardDetailsPanel.status_color(String(r[4]))
		var sec := VBoxContainer.new()
		sec.add_theme_constant_override("separation", 4)
		sec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tk := CardStatusIcons.Token.new(String(r[4]), CardStatusIcons.KIND_BUFF if kind == "buff" else (CardStatusIcons.KIND_DEBUFF if kind == "debuff" else CardStatusIcons.KIND_RUNE), 20.0)
		tk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tk)
		var nl := Gilt.eyebrow("%s ×%d" % [r[0], r[1]], 16, col, 2.0)
		nl.add_theme_font_override("font", Gilt.font("l", 700, 2.0))
		h.add_child(nl)
		if kind != "counter":
			var tag := Gilt.eyebrow("Buff" if kind == "buff" else "Debuff", 13, Gilt.DIM, 1.0)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(tag)
		sec.add_child(h)
		var body := Gilt.body(String(r[3]), int(rules_px) - 1, Gilt.PARCH, true)
		sec.add_child(body)
		v.add_child(sec)
	add_child(v)


## Every text shown (name, tags, stats, rules, statuses), newline separated (tests, debug).
func all_text() -> String:
	var out := PackedStringArray()
	if _name != "":
		out.append(_name)
	_collect(self, out)
	return "\n".join(out)


## Number of times `needle` appears in the shown text.
func count_text(needle: String) -> int:
	return 0 if needle == "" else all_text().count(needle)


func _collect(n: Node, out: PackedStringArray) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	elif n is GiltTag:
		out.append((n as GiltTag).text)
	elif n is CardStatBox:
		var b := n as CardStatBox
		out.append(("%s %s %s" % [b.label, b.value_text(), b.note_text()]).strip_edges())
	for ch in n.get_children():
		_collect(ch, out)
