class_name GiltRulesBlock
extends VBoxContainer
## The card's rules as titled sections (giltlib `secTree` / rulesBlock): each section's title sits on a ribbon in its
## section's colour with its icon, in spaced italic capitals ("ON SUMMON", "ONCE PER TURN"; GiltRibbonHeader, owner
## 10 Dec 2026: the same design as the card's rules back), its text in EB Garamond under it.
## Built from CardText's rule sections ([{title, text}]); keeps the card's wording verbatim.
## `fs` is the body size (side panel 13.5, card details 15, flip back ~10.5).
## Owner D8 (7 Dec 2026): the text's keywords (statuses, categories, AP costs, races, Types, stat and HP changes)
## are in bold and their colours as on the card's rules back (CardKeywords.bbcode).

var fs := 13.5
## Status words become hover links that show the status's effect (StatusHelp).
var link_status := true
## Keywords in bold and colour (CardKeywords); off: the plain text (status links still follow link_status).
var keywords := true


func _init(sections: Array = [], p_fs: float = 13.5, width: float = 0.0, p_link: bool = true) -> void:
	fs = p_fs
	link_status = p_link
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(round(fs * 0.85)))
	if width > 0.0:
		custom_minimum_size.x = width
	set_sections(sections)


## Sections of a card view in display order: its text_parts as [{title, text}] (the card's wording verbatim).
static func sections_of(v: Dictionary) -> Array:
	var out := []
	for p in v.get("text_parts", []):
		out.append({"title": String(p.get("k", "")), "text": String(p.get("t", ""))})
	if out.is_empty() and String(v.get("text", "")) != "":
		out.append({"title": "", "text": String(v.get("text", ""))})
	return out


static func style_for(title: String) -> Array:
	var t := title.strip_edges()
	for k in Gilt.SECTION_STYLE:
		if t.to_lower() == String(k).to_lower():
			return Gilt.SECTION_STYLE[k]
	for k in Gilt.SECTION_STYLE:
		if t.to_lower().begins_with(String(k).to_lower()):
			return Gilt.SECTION_STYLE[k]
	return [Gilt.PARCH, "wand-sparkles"]


func set_sections(sections: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for s in sections:
		var title := String(s.get("title", ""))
		var txt := String(s.get("text", ""))
		var sec := VBoxContainer.new()
		sec.add_theme_constant_override("separation", int(round(fs * 0.35)))
		sec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if title != "":
			# Owner, 10 Dec 2026: the title on a ribbon, as on the card's rules back (GiltRibbonHeader).
			sec.add_child(GiltRibbonHeader.new(title, fs, bool(s.get("stamp", false))))
		if txt != "":
			var b := RichTextLabel.new()
			b.bbcode_enabled = true
			b.fit_content = true
			b.scroll_active = false
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			b.add_theme_font_override("normal_font", Gilt.body_font())
			b.add_theme_font_override("bold_font", Gilt.body_font(CardKeywords.BOLD))
			b.add_theme_font_override("italics_font", Gilt.font("bi", 400))
			b.add_theme_font_size_override("normal_font_size", int(round(fs)))
			b.add_theme_font_size_override("bold_font_size", int(round(fs)))
			b.add_theme_font_size_override("italics_font_size", int(round(fs)))
			b.add_theme_color_override("default_color", Gilt.PARCH)
			b.add_theme_constant_override("line_separation", int(round(fs * 0.18)))
			if keywords:
				b.text = CardKeywords.bbcode(txt, link_status)
			else:
				b.text = StatusHelp.linkify(txt) if link_status else txt
			if link_status:
				StatusHelp.watch_rich(b)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sec.add_child(b)
		add_child(sec)
