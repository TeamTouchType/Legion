class_name StatsDialog
extends Control
## The player's statistics (Decks > Statistics, statistics.png): a Gilt panel beside the side nav with
## the facts from PlayerStats laid out as the design:
##   four hero tiles   duels played, win rate (with a gold ring at the rate), series won, best streak
##                     (with a flame); each with its detail line ("62 online, 4 LAN")
##   RECORDS           the records by mode (online, LAN; games against the bot count nowhere, G1),
##                     fastest win, longest duel, biggest hit, favourite deck,
##                     units summoned (one row each, alternate rows shaded)
##   TIME              time in duels, average duel, average turn
##   CARDS             the most played, best and most drafted cards, each with its art
## A fact the record lacks is simply not shown. The footer's sync line (cloud icon) says where the
## record lives (StatsSync.describe()); the eyebrow names the source. The values count up on open
## (reduce motion: shown at once) and the panel refreshes in place when a cloud copy merges in.
## Close, the close button and Esc close it (`close_requested`; standalone, open() wires it to close()).
## Built on a MenuLeaf (`leaf`) at the design rect.

## Close, the close button or Esc was pressed.
signal close_requested
## Emitted when the dialog closes.
signal closed

## Hero tiles in order: [fact label, icon ("" none, "ring", "flame")].
const TILES := [["Duels played", ""], ["Win rate", "ring"], ["Series won", ""], ["Best win streak", "flame"]]
const RECORD_FACTS := ["Online record", "LAN record", "Fastest win", "Longest duel",
	"Biggest single hit", "Favourite deck", "Units summoned"]
const TIME_FACTS := ["Time in duels", "Average duel", "Average turn"]
const CARD_FACTS := ["Most played card", "Your best card", "Most drafted card"]
## Design rect (620, 150, 920 x 700); the panel grows about its centre to fit a full record.
const RECT := Rect2(620, 150, 920, 700)
const MAX_H := 940.0
const TILE_H := 128.0
## Values that count up on open: a plain count, a percentage, "n turns" / "n damage", "w - l" and
## "a of b". Anything else (times, card and deck names) appears as it is.
const COUNT_RE := "^\\d+(%| turns| damage)?$|^\\d+ - \\d+$|^\\d+ of \\d+$"

## The Gilt panel the statistics are laid out in.
var leaf: MenuLeaf
## The rows that animate in on open: [row, value label, final text] (empty when nothing animates).
var _intro: Array = []
## Facts passed in by the caller (tests, shots): never replaced by the stored record.
var _fixed := false
var _content: VBoxContainer
var _sync_icon: TextureRect
var _sync_label: Label
var _seen_rev := -1
var _seen_state := ""
var _poll := 0.0


## Opens the dialog as a child of `parent` and returns it (standalone: Close and Esc free it).
## `facts` (empty) means the stored record (PlayerStats.facts()).
static func open(parent: Node, facts: Array = []) -> StatsDialog:
	var d := StatsDialog.make(facts)
	d.close_requested.connect(d.close)
	d.show_in(parent)
	return d


## Builds the dialog (not shown) for the menu, which adds it as its Statistics panel.
static func make(facts: Array = []) -> StatsDialog:
	var d := StatsDialog.new()
	d._fixed = not facts.is_empty()
	d._build(facts if not facts.is_empty() else PlayerStats.facts())
	return d


## Adds the dialog to `parent` with the modal's fade, then counts the values up.
func show_in(parent: Node) -> void:
	parent.add_child(self)
	_fit()
	if not UIStyle.reduce_motion:
		modulate.a = 0.0
		leaf.panel.scale = Vector2(0.97, 0.97)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))
		tw.tween_property(leaf.panel, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	count_up()
	Telemetry.refresh_stats()


## Closes the dialog at once with the panel_close cue.
func close() -> void:
	if not is_queued_for_deletion():
		Sfx.play("panel_close")
		closed.emit()
		queue_free()


## Where the facts come from, for the eyebrow: "Synced" or "This computer".
static func source_label(state: String) -> String:
	return "Synced" if state in ["synced", "syncing"] else "This computer"


## The sync line of the footer: "<label> · <detail>".
static func sync_text(info: Dictionary) -> String:
	return String(info["label"]) + ((" · " + String(info["detail"])) if String(info.get("detail", "")) != "" else "")


func _process(delta: float) -> void:
	_poll += delta
	if _poll < 0.5:
		return
	_poll = 0.0
	var info := StatsSync.describe()
	if String(info["state"]) + sync_text(info) != _seen_state:
		_apply_sync(info)
	if not _fixed and PlayerStats.revision != _seen_rev:
		_seen_rev = PlayerStats.revision
		_fill(PlayerStats.facts())


func _apply_sync(info: Dictionary) -> void:
	_seen_state = String(info["state"]) + sync_text(info)
	_sync_label.text = sync_text(info)
	var st := String(info["state"])
	var ok := st == "synced"
	_sync_icon.texture = Gilt.icon("cloud-check" if ok else ("refresh-cw" if st in ["syncing", "pending"] else "monitor"))
	_sync_icon.modulate = Gilt.GOOD if ok else Gilt.MUTED
	leaf.set_eyebrow("Decks  ·  " + source_label(st))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		Sfx.play("back")
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _build(facts: Array) -> void:
	name = "StatsDialog"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = UiLayers.CONFIRM_DIALOG
	leaf = MenuLeaf.new("Decks", "Your Statistics", RECT)
	leaf.close_requested.connect(func(): close_requested.emit())
	add_child(leaf)
	var body := leaf.body
	var footer := leaf.footer
	body.add_theme_constant_override("separation", 24)
	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.add_theme_constant_override("separation", 24)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_content)
	# Footer: the sync line at the left, Close at the right.
	var sync := HBoxContainer.new()
	sync.name = "Sync"
	sync.add_theme_constant_override("separation", 8)
	sync.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sync_icon = Gilt.icon_rect("cloud-check", 16.0, Gilt.GOOD)
	_sync_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync.add_child(_sync_icon)
	_sync_label = Gilt.eyebrow("", 14, Gilt.MUTED, 0.5)
	_sync_label.name = "SyncLabel"
	_sync_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sync.add_child(_sync_label)
	footer.add_child(sync)
	leaf.add_footer_spacer()
	leaf.add_close("Close")
	_seen_rev = PlayerStats.revision
	_fill(facts, true)
	_apply_sync(StatsSync.describe())


## True when fact value `v` counts up on open (see COUNT_RE).
static func counts_up(v: String) -> bool:
	var re := RegEx.create_from_string(COUNT_RE)
	return re.search(v) != null


## `v` with every number scaled by `k` (0..1) and rounded: the frame of a count-up. Values that do
## not count up are returned unchanged.
static func count_text(v: String, k: float) -> String:
	if not counts_up(v):
		return v
	var re := RegEx.create_from_string("\\d+")
	var out := ""
	var at := 0
	for m in re.search_all(v):
		out += v.substr(at, m.get_start() - at) + str(roundi(float(m.get_string()) * clampf(k, 0.0, 1.0)))
		at = m.get_end()
	return out + v.substr(at)


## The opening ceremony: tiles and rows fade in one after another (`stagger`) and each value counts
## up from zero (`count`, QUART OUT). Under reduce motion everything is shown at once. Returns the
## tween, or null when nothing animates.
func count_up() -> Tween:
	var rows := _intro
	_intro = []
	if rows.is_empty() or UIStyle.reduce_motion or not is_inside_tree():
		return null
	var tw := create_tween().set_parallel(true)
	for i in rows.size():
		var row: Control = rows[i][0]
		var val: Label = rows[i][1]
		var final := String(rows[i][2])
		var at := UIStyle.motion("stagger") * i
		row.modulate.a = 0.0
		UIStyle.tween_token(tw, row, "modulate:a", 1.0, "hover").set_delay(at)
		if counts_up(final):
			val.text = count_text(final, 0.0)
			tw.tween_method(func(k: float) -> void:
				if is_instance_valid(val):
					val.text = count_text(final, k), 0.0, 1.0, UIStyle.motion("count")).set_delay(at).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return tw


## The fact labelled `label` in `facts`, or {}.
static func fact(facts: Array, label: String) -> Dictionary:
	for f in facts:
		if String(f["label"]) == label:
			return f
	return {}


## (Re)builds the tiles and lists (or the empty state). `intro`: kept for the opening count-up (a
## refresh while open shows the new values at once).
func _fill(facts: Array, intro: bool = false) -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_intro = []
	if facts.is_empty():
		_content.add_child(_empty_state())
		_fit()
		return
	var tiles := HBoxContainer.new()
	tiles.name = "Tiles"
	tiles.add_theme_constant_override("separation", 14)
	for t in TILES:
		var f := fact(facts, String(t[0]))
		if f.is_empty():
			continue
		var tile := _tile(f, String(t[1]))
		tiles.add_child(tile)
		if intro:
			_intro.append([tile, tile.get_meta("value_label"), String(tile.get_meta("value_final"))])
	if tiles.get_child_count() > 0:
		_content.add_child(tiles)
	var cols := HBoxContainer.new()
	cols.name = "Columns"
	cols.add_theme_constant_override("separation", 32)
	_content.add_child(cols)
	var left := _column(cols, "Records", facts, RECORD_FACTS, intro)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	var time := _column(right, "Time", facts, TIME_FACTS, intro)
	var cards := CARD_FACTS.filter(func(l): return not fact(facts, l).is_empty())
	if not cards.is_empty():
		if time.get_child_count() > 0:
			var g := Control.new()
			g.custom_minimum_size = Vector2(4, 8)
			right.add_child(g)
		var sec := GiltSection.new("Cards")
		sec.name = "Section_Cards"
		right.add_child(sec)
		for l in cards:
			right.add_child(_card_row(fact(facts, l)))
	if left.get_child_count() == 0:
		left.visible = false
	_fit()


## A column of fact rows under a section label (the label only when a row exists).
func _column(parent: Container, title: String, facts: Array, labels: Array, intro: bool) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Column_" + title
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	var n := 0
	for l in labels:
		var f := fact(facts, String(l))
		if f.is_empty():
			continue
		if n == 0:
			v.add_child(GiltSection.new(title))
		var row := _row(f, n % 2 == 0)
		v.add_child(row)
		if intro:
			_intro.append([row, row.get_meta("value_label"), String(f["value"])])
		n += 1
	return v


## Sizes the panel to its content: the design rect, taller (about the same centre) for a long record.
func _fit() -> void:
	var need := leaf.panel.get_combined_minimum_size().y
	var h := clampf(need, RECT.size.y, MAX_H)
	var y := clampf(RECT.get_center().y - h / 2.0, 30.0, 1000.0 - 30.0 - h)
	leaf.set_rect(Rect2(RECT.position.x, roundf(y), RECT.size.x, roundf(h)))


func _empty_state() -> Control:
	var v := VBoxContainer.new()
	v.name = "Empty"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	var ic := Gilt.icon_rect("trophy", 48.0, Gilt.GOLD)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var t := Gilt.heading("No duels yet", 22, Gilt.IVORY, 2.0)
	t.name = "Title"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := Gilt.body("Finish a duel and your record, favourite cards and best streaks will appear here.", 15, Gilt.MUTED, true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(420, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	return v


## A hero tile: italic label, the value in large Cinzel (with the win-rate ring or the streak flame)
## and the detail line under it.
func _tile(f: Dictionary, icon: String) -> Control:
	var label := String(f["label"])
	var value := String(f["value"])
	var detail := String(f.get("detail", ""))
	var big := value
	if label == "Series won" and value.contains(" of "):
		big = value.get_slice(" of ", 0)
		detail = "of %s series played" % value.get_slice(" of ", 1)
	elif label == "Best win streak" and detail.begins_with("current streak "):
		detail = "Current streak · " + detail.trim_prefix("current streak ")
	detail = detail.replace(", ", " · ")
	var t := Tile.new()
	t.name = "Tile_" + label.replace(" ", "")
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, 18)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var l := Gilt.eyebrow(label, 12, Gilt.GOLD, 3.0)
	l.name = "Label"
	l.uppercase = true
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	if icon == "ring":
		var ring := WinRing.new(float(value.trim_suffix("%")) / 100.0)
		ring.name = "WinRing"
		ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ring)
	elif icon == "flame":
		var fl := Gilt.icon_rect("flame", 28.0, Color("e8564a"))
		fl.name = "Flame"
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(fl)
	var val := Gilt.heading(big, 38, Gilt.GOLD_L, 2.0, true, 700)
	val.name = "Value"
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(val)
	if detail != "":
		var d := Gilt.eyebrow(detail, 13, Gilt.MUTED, 0.5)
		d.name = "Detail"
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(d)
	t.set_meta("value_label", val)
	t.set_meta("value_final", big)
	return t


## One fact row: label (and its detail underneath) at the left, the value in Cinzel at the right.
func _row(f: Dictionary, shaded: bool) -> Control:
	var pc := Row.new(shaded)
	pc.name = "Row_" + String(f["label"]).replace(" ", "")
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 11)
	m.add_theme_constant_override("margin_bottom", 11)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(left)
	left.add_child(Gilt.body(String(f["label"]), 16, Gilt.PARCH))
	if String(f.get("detail", "")) != "":
		var d := Gilt.eyebrow(String(f["detail"]), 12, Gilt.DIM, 0.5)
		d.name = "Detail"
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.custom_minimum_size = Vector2(120, 0)
		left.add_child(d)
	var val := Gilt.heading(String(f["value"]), 16, Gilt.IVORY, 1.0, false)
	val.name = "Value"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	pc.set_meta("value_label", val)
	return pc


## A card fact (most played / best / most drafted): the card's art, its name and the fact's line.
func _card_row(f: Dictionary) -> Control:
	var box := Row.new(false, true)
	box.name = "Card_" + String(f["label"]).replace(" ", "")
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var art := ArtThumb.new(StatsDialog.card_id_named(String(f["value"])))
	art.name = "Art"
	h.add_child(art)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var nm := Gilt.heading(String(f["value"]), 15, Gilt.IVORY, 0.5)
	nm.name = "Value"
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	line.add_child(Gilt.eyebrow(String(f["label"]), 13, Gilt.GOLD, 0.5))
	if String(f.get("detail", "")) != "":
		var d := Gilt.eyebrow("  ·  " + String(f["detail"]), 13, Gilt.MUTED, 0.5)
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(d)
	return box


## The id of the card called `n` (names shared by several cards carry their Type: "Basic Mage
## (Water)"), or 0.
static func card_id_named(n: String) -> int:
	CardDB.ensure_loaded()
	var base := n
	var type := ""
	if n.ends_with(")") and n.contains(" ("):
		base = n.get_slice(" (", 0)
		type = n.get_slice(" (", 1).trim_suffix(")")
	for c in CardDB.all():
		if String(c["name"]) == base and (type == "" or String(c.get("type", "")) == type):
			return int(c["id"])
	return 0


## A hero tile surface: a dark well with a faint gold wash and a thin gold line.
class Tile extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, TILE_H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Gilt.INK, Color.TRANSPARENT, 3.0)
		var c0 := Color(0.831, 0.686, 0.416, 0.05)
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
			PackedColorArray([c0, Color(c0, 0.0), Color(c0, 0.0), c0]))
		GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE, 3.0)


## A list row surface: shaded rows #0B090866; a card row is a framed well.
class Row extends Control:
	var shaded := false
	var framed := false

	func _init(p_shaded: bool = false, p_framed: bool = false) -> void:
		shaded = p_shaded
		framed = p_framed
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		var m := Vector2.ZERO
		for c in get_children():
			if c is Control:
				m = m.max((c as Control).get_combined_minimum_size())
		return m

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if framed:
			GiltDraw.box(self, r, Gilt.INK_SOFT, Gilt.LINE_SOFT, 3.0)
		elif shaded:
			GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.4), Color.TRANSPARENT, 2.0)


## The win-rate ring: a 40 px dark ring with a gold gradient arc over `k` of it, from the top.
class WinRing extends Control:
	var k := 0.0

	func _init(p_k: float = 0.0) -> void:
		k = clampf(p_k, 0.0, 1.0)
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		draw_arc(c, 18.0, 0.0, TAU, 64, Color("2a221a"), 4.0, true)
		if k <= 0.0:
			return
		var n := maxi(2, int(64 * k))
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in n + 1:
			var a := -PI / 2.0 + TAU * k * float(i) / float(n)
			var p := c + Vector2(cos(a), sin(a)) * 18.0
			pts.append(p)
			var t := clampf((p.y - 2.0) / 36.0, 0.0, 1.0)
			cols.append(Gilt.GOLD_GRAD[0].lerp(Gilt.GOLD_GRAD[1], t / 0.55) if t < 0.55 else Gilt.GOLD_GRAD[1].lerp(Gilt.GOLD_GRAD[2], (t - 0.55) / 0.45))
		draw_polyline_colors(pts, cols, 4.0, true)


## A card's art at 46 x 64 with a thin gold line (cover-cropped to the top of the art).
class ArtThumb extends Control:
	var id := 0
	var _tex: Texture2D

	func _init(p_id: int = 0) -> void:
		id = p_id
		custom_minimum_size = Vector2(46, 64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p := CardArt.path_for(id) if id > 0 else ""
		_tex = load(p) if p != "" and ResourceLoader.exists(p) else null

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, 3.0)
		if _tex != null:
			GiltDraw.tex_cover(self, _tex, r.grow(-1.0), Color.WHITE, Vector2(0.5, 0.25))
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.6), 3.0)
