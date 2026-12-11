class_name CardPips
extends Control
## The line under a card in the collection grids (card-list.png / deck-builder.png): diamond pips and a
## short italic label, centred. Drawn in one pass (no child nodes), so ~235 of them cost nothing to filter.
##   owned mode  (card list):    "◆◆◇  2 owned"; none owned reads "◇◇◇  Not owned" dimmed.
##   deck mode   (deck builder): "◆◆  2 in deck" while the deck holds copies, else "◇◇◇  3 owned" dimmed.
##   form mode   (a transformation-only form): the Transform blossom icon and "Transformed".
## Owner feedback D1 (6 Dec 2026): the collection grids show the label alone ("3 owned", "2 in deck"):
## they set `dots` false. The Card Details line keeps its diamonds.
## Owner, 10 Dec 2026 (evening; design/card-collection.md): the counts are the player's real copies (CardCollection).
## The grids' owned line is compact ("×2"; `compact`); the deck builder's reads copies in the deck of copies owned
## ("1/2 in deck"), in pale gold once every owned copy is in (`full`) and in ember red when an older deck holds more
## than are owned (`over`). A free card (CardCollection.is_free; none since 11 Dec 2026) reads "Free" (set_free) or "N in
## deck"; a locked card (none owned) shows no label: its footer's gem price says it (CardOwnFoot).

const PIP := 8.0
const GAP := 6.0
## Gap between the pips and the label.
const LABEL_GAP := 8.0
const FONT_PX := 13
## Most pips drawn (more copies read from the label).
const MAX_PIPS := 3

var mode := "owned"
## Lit pips (owned copies, or copies in the deck).
var lit := 0
## Pips drawn (the copy limit / owned count).
var total := 3
## The label drawn after the pips.
var text := ""
## Dim the whole line (not in the deck / not owned).
var dim := false
## Label size (the card details line reads a little larger).
var font_px := FONT_PX
## Text after the label in the same colour (" · 2 in Embers of Drakmoor").
var suffix := ""
## Draw the diamond pips before the label (false: the label alone, centred; the form icon stays).
var dots := true:
	set(v):
		dots = v
		queue_redraw()
## Owned mode reads "×N" (the grids) instead of "N owned" (the Card Details).
var compact := false
## Deck mode: every owned copy is in the deck (the label in pale gold).
var full := false
## Deck mode: the deck holds more copies than are owned (the label in ember red).
var over := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 18)


## Owned mode: `owned` of `of` copies.
func set_owned(owned: int, of: int = 3) -> void:
	mode = "owned"
	lit = owned
	total = maxi(1, mini(maxi(of, owned), MAX_PIPS))
	dim = owned <= 0
	full = false
	over = false
	if compact:
		text = "" if owned <= 0 else "×%d" % owned
	else:
		text = "Not owned" if owned <= 0 else "%d owned" % owned
	queue_redraw()


## Owned mode for a free card (a Basic Unit: owned without limit).
func set_free() -> void:
	mode = "owned"
	lit = 0
	total = 0
	dim = true
	full = false
	over = false
	text = "Free"
	queue_redraw()


## Deck mode: `in_deck` copies in the deck being built of `owned` copies owned (`free`: a free card, no limit).
func set_in_deck(in_deck: int, owned: int = 3, free: bool = false) -> void:
	mode = "deck"
	full = false
	over = false
	if in_deck > 0:
		lit = in_deck
		total = mini(in_deck, MAX_PIPS)
		dim = false
		if free:
			text = "%d in deck" % in_deck
		else:
			text = "%d/%d in deck" % [in_deck, owned]
			full = in_deck == owned
			over = in_deck > owned
	else:
		lit = 0
		total = maxi(1, mini(owned, MAX_PIPS))
		dim = true
		text = "Free" if free else ("" if owned <= 0 else "×%d" % owned)
	queue_redraw()


## Form mode: a transformation-only form (it is never owned or put in a deck).
func set_form() -> void:
	mode = "form"
	lit = 0
	total = 0
	dim = false
	text = "Transformed"
	queue_redraw()


## The full label drawn after the pips.
func label() -> String:
	return text + suffix


## The width the line draws (pips, gap and label; 0 for nothing).
func content_width() -> float:
	var f := _font()
	var tw := f.get_string_size(label(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x if label() != "" else 0.0
	var lead := 13.0 if mode == "form" else (total * PIP + (total - 1) * GAP if total > 0 and dots else 0.0)
	return lead + (LABEL_GAP if lead > 0.0 and tw > 0.0 else 0.0) + tw


## The label's font: a copy count ("×2") in Cinzel (the italic's old-style figures read too small), words in the italic.
func _font() -> Font:
	if text.begins_with("×"):
		return Gilt.heading_font(1.5, 600)
	return Gilt.label_font(1.0 if font_px <= FONT_PX else 0.5)


func _draw() -> void:
	var f := _font()
	var shown := label()
	var tw := f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var lead := 0.0
	if mode == "form":
		lead = 13.0
	elif total > 0 and dots:
		lead = total * PIP + (total - 1) * GAP
	var w := lead + (LABEL_GAP if lead > 0.0 else 0.0) + tw
	var x := floorf((size.x - w) / 2.0)
	var cy := size.y / 2.0
	var a := 1.0
	if mode == "form":
		var ic := Gilt.icon("refresh-cw")
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(x, cy - 6.5), Vector2(13, 13)), false, Color(TransformGlyph.COLOR, 0.9))
	elif dots:
		var dark := Color("2a221a")
		for i in total:
			var c := Vector2(x + PIP / 2.0 + i * (PIP + GAP), cy)
			if i < lit:
				GiltDraw.diamond(self, c, PIP)
			else:
				GiltDraw.diamond(self, c, PIP, PIP, 1.0, [dark, dark, dark], Color(Gilt.GOLD_D, 0.9 if not dim else 0.6))
	x += lead + (LABEL_GAP if lead > 0.0 else 0.0)
	var col := Gilt.DIM if dim else (Color(TransformGlyph.COLOR, 0.85) if mode == "form" else Gilt.PARCH)
	if compact and mode == "owned" and not dim:
		col = Gilt.MUTED   # the owned count is quiet (owner: "subtly")
	if over:
		col = Color("f07a6a")
	elif full:
		col = Gilt.GOLD_L
	col.a *= a
	var asc := f.get_ascent(font_px)
	var y := (size.y - (asc + f.get_descent(font_px))) / 2.0 + asc
	draw_string(f, Vector2(x, y), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, col)
