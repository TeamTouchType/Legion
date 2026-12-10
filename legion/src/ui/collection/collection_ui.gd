class_name CollectionUi
extends RefCounted
## Shared pieces of the Gilt collection screens (UI redesign, owner 5 Dec 2026; designs card-list,
## card-details, deck-list, deck-builder in ~/Pictures/legion/screens): the page frame (backdrop and the
## CARDS · DECKS top bar), a card's tag row, its rules sections, short stat and time lines, and the
## Gilt look for the stock OptionButton / MenuButton / LineEdit the browser keeps for its API.
## Display only: nothing here reads or changes game state.

## The top bar's tabs (owner, 5 Dec: the card list and the deck list; no Codex). Owner DL1 (7 Dec 2026): they
## read "Cards" and "Decks" (the main menu item that opens them is now "Collection"). Owner, 8 Dec 2026: Decks on the
## left, Cards on the right.
const TABS := ["Decks", "Cards"]
const TAB_COLLECTION := 1
const TAB_DECKS := 0
## Content left edge and top of the filter row in the 1600 x 1000 frame (the designs' 48; the row's top is
## GiltTopBar.H + CardBrowser.FILTER_GAP: owner, 10 Dec 2026 (b) #40, the search, filters and sort centred between the
## top bar and the lists' clip edge, which is FILTER_GAP under the row; it was the designs' 98, 2 px over the clip).
const LEFT := 48.0
const TOP := 92.0
## Right-hand panels: their top (the filter row's), and the bottom of every page's content.
const PANEL_TOP := TOP
const PANEL_BOTTOM := 960.0
## Owner, 9 Dec 2026, batch 4 ("the transition between decks and cards should be faster"): the first switch to Cards
## loaded every card's art on the main thread under the black fade (~1.2 s of a ~1.6 s first build). The Decks page
## (where the menu's Collection lands) warms the art on worker threads this many seconds after it opens (after its
## fade in), so the Cards page builds from art already in memory.
const ART_WARM_DELAY := 0.6

## Card art paths still loading on worker threads (warm_card_art), and the loaded textures held, so the card faces'
## own load() of them (CardArt) returns at once.
static var _art_pending: Array = []
static var _art_held: Dictionary = {}
static var _art_started := false


## Starts loading every card's art on worker threads (once per run; batch 4, ART_WARM_DELAY): never blocks the main
## thread, and a page that needs a texture before its turn simply waits for that one load. A timer under the scene
## tree's root collects the finished loads and frees itself once all are in. Skipped in headless runs (tests and
## tools draw no card) unless `even_headless`.
static func warm_card_art(even_headless: bool = false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _art_started or tree == null or tree.root == null:
		return
	if DisplayServer.get_name() == "headless" and not even_headless:
		return
	_art_started = true
	CardDB.ensure_loaded()
	for d in CardDB.all():
		var p := CardArt.path_for(int(d["id"]))
		if _art_held.has(p) or _art_pending.has(p) or not ResourceLoader.exists(p):
			continue
		if ResourceLoader.load_threaded_request(p, "Texture2D") == OK:
			_art_pending.append(p)
	if _art_pending.is_empty():
		return
	var t := Timer.new()
	t.name = "CardArtWarm"
	t.wait_time = 0.05
	t.timeout.connect(func():
		if collect_card_art():
			t.queue_free())
	tree.root.add_child(t)
	t.start()


## Collects the art loads that finished (warm_card_art); true once none is pending.
static func collect_card_art() -> bool:
	for i in range(_art_pending.size() - 1, -1, -1):
		var p: String = _art_pending[i]
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_art_held[p] = ResourceLoader.load_threaded_get(p)
		_art_pending.remove_at(i)
	return _art_pending.is_empty()


## Number of card art textures warm_card_art() holds, and of loads still running (tests, dev drivers).
static func warm_art_counts() -> Vector2i:
	return Vector2i(_art_held.size(), _art_pending.size())


## Lays the page backdrop and the top bar on `host` (a full-rect screen): the back crumb reads `back_text`,
## the tabs show `tab` active. Returns the bar (connect back_pressed / tab_selected).
static func frame(host: Control, tab: int, back_text: String = "Main menu") -> GiltTopBar:
	host.add_child(GiltBackdrop.new("page"))
	var bar := GiltTopBar.new(back_text, "", true)
	bar.set_tabs(TABS, tab)
	host.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = GiltTopBar.H
	return bar


## The label of tab `i` of a top bar built by frame() ("" when absent).
static func tab_text(bar: GiltTopBar, i: int) -> String:
	return bar.tabs[i].text if bar != null and i >= 0 and i < bar.tabs.size() else ""


## The card's category as a tag word: "Unit" (Basic units too), "Spell", "Fusion" ...
static func category_word(v: Dictionary) -> String:
	var cat := String(v.get("category", ""))
	match cat:
		"basic_unit", "unit": return "Unit"
		"fusion": return "Fusion"
		"arcane": return "Arcane"
		"spirit": return "Spirit"
	return cat.capitalize()


## The cost as a tag: "3 AP", "Fusion", "2 Rune", "Spirit"... ("" for none).
static func cost_word(v: Dictionary) -> String:
	var kind := String(v.get("cost_kind", "ap"))
	if kind == "ap":
		var c = v.get("printed_cost", v.get("cost"))
		return "" if c == null else "%d AP" % int(c)
	return String(v.get("cost_text", kind.capitalize()))


## The tag row of a card (card-list side panel, card details): category, cost (gem icon), race (its
## pennant icon) and Type (its icon), then Transforms for a card with a transformation. `px` is the tag
## height's font size.
static func tags(v: Dictionary, with_transform: bool = false) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.name = "Tags"
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(GiltTag.new(category_word(v), "", Gilt.category_color(String(v.get("category", "")))))
	var cw := cost_word(v)
	if cw != "" and cw != category_word(v):
		row.add_child(GiltTag.new(cw, "gem", Gilt.GOLD))
	var race := String(v.get("race", "")) if v.get("race") != null else ""
	if race != "":
		row.add_child(GiltTag.new(race, "", Gilt.GOLD, Gilt.race_icon(race)))
	var type := String(v.get("type", "")) if v.get("type") != null else ""
	if type != "" and CardDetailsPanel.is_unit_view(v):
		row.add_child(GiltTag.new(type, "", Gilt.type_color(type), Gilt.type_icon(type)))
	if with_transform and transforms(v):
		row.add_child(GiltTag.new("Transforms", "refresh-cw", TransformGlyph.COLOR))
	return row


## True when the card in `v` is part of a transformation line (it transforms, or is a transformed form).
static func transforms(v: Dictionary) -> bool:
	var id := int(v.get("id", -1)) if v.get("id") != null else -1
	return id >= 0 and (CardDB.transforms_into(id) != -1 or CardDB.transformation_base(id) != id)


## The card's rules as display sections [{title, text}], split by timing exactly as every details view
## splits them (CardDetailsPanel.split_timings: one block per Once Per Turn effect). Wording verbatim.
static func rule_sections(v: Dictionary) -> Array:
	var parts: Array = v.get("text_parts", [])
	if parts.is_empty() and String(v.get("text", "")) != "":
		parts = [{"k": "", "t": String(v["text"])}]
	var out: Array = []
	for p0 in parts:
		for p in CardDetailsPanel.split_timings(p0):
			out.append({"title": String(p.get("k", "")), "text": String(p.get("t", ""))})
	return out


## "ATK 6 · DEF 4" for a unit ("?" for a stat that varies), the category word for anything else.
static func stat_line(v: Dictionary) -> String:
	if not CardDetailsPanel.is_unit_view(v):
		return category_word(v)
	var a = v.get("printed_atk", v.get("atk"))
	var d = v.get("printed_def", v.get("def"))
	return "ATK %s  ·  DEF %s" % ["?" if a == null else str(a), "?" if d == null else str(d)]


## A Gilt empty state: a Lucide `icon` in a thin gold ring, a Cinzel title and an optional secondary
## button (`action` text, `on_action`). No hint line (show, don't tell). Named "EmptyState".
static func empty_state(icon: String, title: String, action: String = "", on_action: Callable = Callable()) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "EmptyState"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Ring.new(icon)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ring)
	var t := Gilt.heading(title.to_upper(), 16, Gilt.PARCH, 3.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if action != "":
		var b := GiltButton.new(action, "secondary", "", 13)
		b.height = 40.0
		b.pad_x = 20.0
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if on_action.is_valid():
			b.pressed.connect(on_action)
		v.add_child(b)
	return v


## A 56 px ring (dark fill, thin gold line) holding a Lucide icon: empty states, the New Deck tile.
class Ring extends Control:
	var icon_name := ""
	var px := 56.0
	var icon_px := 22.0

	func _init(p_icon: String = "plus", p_px: float = 56.0, p_icon_px: float = 22.0) -> void:
		icon_name = p_icon
		px = p_px
		icon_px = p_icon_px
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8), Color(0.788, 0.631, 0.369, 0.6), size.y / 2.0)
		var ic := Gilt.icon(icon_name)
		if ic != null:
			draw_texture_rect(ic, Rect2(r.get_center() - Vector2(icon_px, icon_px) / 2.0, Vector2(icon_px, icon_px)), false, Gilt.GOLD_L)


## Draws the card's cost gem (the card's own gem part: gold hex, Fusion swirl, Spirit silver) with its cost
## in dark Cinzel into `r` (deck rows, the AP curve).
static func draw_cost_gem(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var kind := String(v.get("cost_kind", "ap"))
	var cat := String(v.get("category", ""))
	var tex := Gilt.part("cost_gem")
	var show_text := true
	var rr := r
	if kind == "fusion" or cat == "fusion":
		tex = Gilt.part("cost_gem_fusion")
		var s := r.size.x * 1.02
		rr = Rect2(r.get_center() - Vector2(s, s) / 2.0, Vector2(s, s))
		show_text = false
	elif kind == "spirit" or cat == "spirit":
		tex = Gilt.part("cost_gem_spirit")
	GiltDraw.tex(ci, tex, rr)
	var label := GiltCardFace.cost_label(v)
	if not show_text or label == "":
		return
	var fs := int(round(r.size.y * (0.5 if label.length() < 2 else 0.36)))
	GiltDraw.text_centered(ci, Gilt.heading_font(0.0, 700), Rect2(r.position + Vector2(0, -0.5), r.size), label, fs,
		Color(0.169, 0.102, 0.016), 0.0)


## A short "when" for a unix time: "just now", "5 min ago", "2 h ago", "yesterday", "3 days ago",
## "last week", "3 weeks ago", or the date.
static func ago(t: int, now: int = -1) -> String:
	var n := now if now >= 0 else int(Time.get_unix_time_from_system())
	var s := maxi(0, n - t)
	if s < 60:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400:
		return "%d h ago" % (s / 3600)
	var d := s / 86400
	if d == 1:
		return "yesterday"
	if d < 7:
		return "%d days ago" % d
	if d < 14:
		return "last week"
	if d < 35:
		return "%d weeks ago" % (d / 7)
	return Time.get_date_string_from_unix_time(t)


# ---------------------------------------------------------------- the Gilt look for stock controls

## The design's thin scroll bar (card-list.png): a 2 px #2A221A track and a 4 px gold gradient thumb, 12 px
## from the content. Set as the `theme` of a ScrollContainer (overrides the house track locally).
static func scroll_theme() -> Theme:
	var th := Theme.new()
	var track := StyleBoxLine.new()
	track.vertical = true
	track.thickness = 2
	track.color = Color("2a221a")
	track.content_margin_left = 2
	track.content_margin_right = 2
	var thumbs := []
	for k in [0.85, 1.0, 1.12]:
		var g := StyleBoxTexture.new()
		g.texture = Gilt.vgrad(Gilt.GOLD_GRAD, [0.0, 0.55, 1.0])
		g.modulate_color = Color(k, k, k)
		g.content_margin_left = 2
		g.content_margin_right = 2
		g.content_margin_top = 20
		g.content_margin_bottom = 20
		thumbs.append(g)
	th.set_stylebox("scroll", "VScrollBar", track)
	th.set_stylebox("scroll_focus", "VScrollBar", track)
	th.set_stylebox("grabber", "VScrollBar", thumbs[0])
	th.set_stylebox("grabber_highlight", "VScrollBar", thumbs[1])
	th.set_stylebox("grabber_pressed", "VScrollBar", thumbs[2])
	th.set_constant("scrollbar_v_separation", "ScrollContainer", 12)
	return th


## A Gilt input box stylebox: ink fill, 1 px gold line (brighter when `hot`), 3 px corners, 14 px sides.
static func box_style(hot: bool = false, fill: Color = Color(0.043, 0.035, 0.031, 0.8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = Color(Gilt.GOLD_HI, 0.85) if hot else Gilt.LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = true
	return sb


## Styles an OptionButton (the browser's Sort) as a Gilt select: ink box, EB Garamond 16, gold chevron,
## the Gilt popup.
static func style_option(o: OptionButton) -> void:
	_style_button(o, Gilt.body_font(), 16)
	o.add_theme_icon_override("arrow", Gilt.icon_tex("chevron-down", 15, Gilt.GOLD))
	GiltPopup.style(o.get_popup())


## Styles a MenuButton filter as a Gilt select; `italic` uses the Cormorant italic value face
## ("All Categories").
static func style_menu_button(b: MenuButton, italic: bool = true) -> void:
	_style_button(b, Gilt.label_font(0.5) if italic else Gilt.body_font(), 15 if italic else 16)
	GiltPopup.style(b.get_popup())


static func _style_button(b: Button, f: Font, fs: int) -> void:
	var n := box_style(false)
	var h := box_style(true)
	for st in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, n)
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, h)
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fs)
	for c in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Gilt.PARCH)
	b.add_theme_color_override("font_hover_color", Gilt.GOLD_L)
	b.add_theme_color_override("font_disabled_color", Gilt.DIM)
	b.add_theme_constant_override("h_separation", 10)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Gives a LineEdit the Gilt input look (ink well, thin gold line, gold when focused; ember when `err`).
static func style_edit(le: LineEdit, err: bool = false) -> void:
	var n := box_style(false, Color(0.043, 0.035, 0.031, 0.7))
	var f := box_style(true, Color(0.043, 0.035, 0.031, 0.7))
	if err:
		n.border_color = Color(Gilt.BAD, 0.8)
		f.border_color = Gilt.BAD
	le.add_theme_stylebox_override("normal", n)
	le.add_theme_stylebox_override("focus", f)
	le.add_theme_stylebox_override("read_only", n)
	le.add_theme_font_override("font", Gilt.body_font())
	le.add_theme_font_size_override("font_size", 15)
	le.add_theme_color_override("font_color", Gilt.PARCH)
	le.add_theme_color_override("font_placeholder_color", Gilt.DIM)
	le.add_theme_color_override("caret_color", Gilt.GOLD_L)
	le.add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
