class_name SeriesPanel
extends GiltPanel
## "THE SERIES" panel at the right of the series pages (deck-select.png, reward-screen.png): the italic
## caption, the series dial, the two players with their scores and live status, then a titled list
## (RULES on the deck choice, GAMES on the rewards) and, at the bottom, an optional action (READY).
## A GiltPanel (leather, gold line, ornaments) laid out top to bottom with the design's spacing.
##
##     var sp := SeriesPanel.new(3, true)
##     var you := sp.add_player("You", 0, true)
##     var list := sp.add_section("Rules")
##     list.add_child(SeriesPanel.rule_item("heart", "Both players start at 60 HP"))
##     sp.add_bottom(ready_button)

## Width inside the panel's padding at its page size (340 px, place_right).
const INNER_W := 340.0 - 56.0

var box: VBoxContainer
var dial: SeriesDial
var players: Array = []
var bottom: VBoxContainer
var _spacer: Control


func _init(best_of: int = 3, orbit: bool = true, gap: int = 22) -> void:
	super(Vector4(28, 28, 28, 28), true)
	name = "SeriesPanel"
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var cap := Gilt.eyebrow("THE SERIES", 13, Gilt.GOLD, 5.0)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.name = "Caption"
	box.add_child(cap)
	dial = SeriesDial.new(best_of, 150.0 if orbit else 132.0, orbit)
	dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(dial)
	_spacer = Control.new()
	_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_spacer)
	bottom = VBoxContainer.new()
	bottom.name = "Bottom"
	bottom.add_theme_constant_override("separation", 12)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.visible = false
	box.add_child(bottom)


## Owner, 8 Dec 2026: the draft's series header takes less height (a smaller dial and player rows), so the drafted
## cards under it get more room. 10 Dec 2026: smaller still, and on the rewards page too.
const COMPACT_DIAL := 78.0
const COMPACT_GAP := 8


## The compact header (COMPACT_DIAL, SeriesPlayerRow.compact) for the draft and rewards pages; call after adding
## the players.
func make_compact() -> void:
	dial.set_px(COMPACT_DIAL)
	box.add_theme_constant_override("separation", COMPACT_GAP)
	for r in players:
		(r as SeriesPlayerRow).compact = true


## Adds a node above the spacer (after what is already there).
func add_item(c: Control) -> Control:
	box.add_child(c)
	box.move_child(c, _spacer.get_index())
	return c


## Adds `c` above the spacer as the part that takes the panel's free height (the spacer gives way to it): a
## list that scrolls, as "Your draft".
func add_fill(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_item(c)
	_spacer.visible = false
	return c


## Diamond pips under the dial: one per game of the series, the games played lit.
func add_game_pips(best_of: int, played: int) -> GiltPips:
	var p := GiltPips.new(best_of, played, 12.0, 6.0)
	p.name = "GamePips"
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(p)
	box.move_child(p, dial.get_index() + 1)
	return p


## A player row (name, score; the status is set on the returned row).
func add_player(nm: String, score: int, score_gold: bool) -> SeriesPlayerRow:
	var r := SeriesPlayerRow.new(nm, score, score_gold)
	r.name = "Player%d" % players.size()
	players.append(r)
	add_item(r)
	return r


## A section title with its fading line ("RULES ———") and the list under it; returns the list.
func add_section(title: String) -> VBoxContainer:
	var s := GiltSection.new(title, 13)
	s.name = "Section" + title.capitalize().replace(" ", "")
	add_item(s)
	var list := VBoxContainer.new()
	list.name = title.capitalize().replace(" ", "") + "List"
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation", 10)
	add_item(list)
	return list


## The bottom action (READY): shown under the spacer, at the panel's foot.
func add_bottom(c: Control) -> Control:
	bottom.visible = true
	bottom.add_child(c)
	return c


## One rule of the RULES list: a gold Lucide icon and the rule in EB Garamond.
static func rule_item(icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Gilt.icon_rect(icon, 15.0, Gilt.GOLD)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := Gilt.body(text, 15, Gilt.PARCH)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## One game of the GAMES list: a diamond (lit once played), the title in Cinzel and an italic sub line.
static func game_item(title: String, sub: String, played: bool) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := GiltDiamond.new(9.0, played)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not played:
		d.modulate.a = 0.75
	h.add_child(d)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := Gilt.heading(title, 14, Gilt.IVORY if played else Gilt.MUTED, 1.0, false)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	v.add_child(t)
	if sub != "":
		v.add_child(Gilt.eyebrow(sub, 13, Gilt.DIM, 0.5))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	return m
