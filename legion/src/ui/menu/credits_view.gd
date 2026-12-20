class_name CreditsView
extends ScrollArea
## Third-party asset credits and licences from data/credits.json: each section under a Gilt section label, its paragraphs
## at a comfortable reading size, 24 px fade masks while more lies above or below.

const PATH := "res://data/credits.json"
const PX := 16
const COLOR := Color("ddd3bf")
const LEADING := 5
## The gap above a section heading.
const HEAD_GAP := 20

## Opens a credits link (tests swap it out so no browser opens).
static var link_opener: Callable = open_in_browser


## Opens web address `url` in the player's browser.
static func open_in_browser(url: String) -> void:
	OS.shell_open(url)


func _init() -> void:
	super()
	name = "Credits"
	custom_minimum_size = Vector2(0, 200)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	set_content(v)
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var first := true
	for sec in (data.get("sections", []) if data is Dictionary else []):
		if not first:
			var g := Control.new()
			g.custom_minimum_size = Vector2(0, HEAD_GAP - 6)
			v.add_child(g)
		first = false
		var h := GiltSection.new(String(sec.get("title", "")))
		h.name = "Section"
		v.add_child(h)
		for line in sec.get("lines", []):
			v.add_child(_line(String(line)))
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(0, 24)   # the last line can scroll clear of the bottom fade
	v.add_child(tail)


## One paragraph. Its [url=https://...]label[/url] links show their short label in pale gold, the address as the tooltip
## while hovered, and open it on a click (link_opener) with the select cue. A raw address is never printed, so nothing
## wraps mid-path.
static func _line(line: String) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.set_meta("credit_line", true)
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_override("normal_font", Gilt.body_font())
	rt.add_theme_font_override("bold_font", Gilt.body_font(600))
	rt.add_theme_font_size_override("normal_font_size", PX)
	rt.add_theme_font_size_override("bold_font_size", PX)
	rt.add_theme_color_override("default_color", COLOR)
	rt.add_theme_constant_override("line_separation", LEADING)
	var gold := Gilt.GOLD_L.to_html(false)
	var link := RegEx.create_from_string("\\[url=([^\\]]+)\\](.*?)\\[/url\\]")
	rt.text = link.sub(line, "[url=$1][color=#%s]$2[/color][/url]" % gold, true)
	rt.meta_hover_started.connect(func(meta: Variant) -> void:
		rt.tooltip_text = String(meta)
		rt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
	rt.meta_hover_ended.connect(func(_meta: Variant) -> void:
		rt.tooltip_text = ""
		rt.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	rt.meta_clicked.connect(func(meta: Variant) -> void:
		var url := String(meta)
		if url.begins_with("https://"):
			Sfx.play("select")
			link_opener.call(url))
	return rt
