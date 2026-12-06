class_name DeckCrest
extends Control
## A deck's crest on its tile (deck-select.png): the card's crimson race pennant (34 x 62) with the deck's
## main Race icon on it; a deck with no Race gets the plain grey pennant and no icon (owner, 5 Dec 2026).

## The deck's main Race ("" = none).
var race := ""
## Kept for older callers: the deck's main Types (not drawn on the Gilt crest).
var types: Array = []


func _init(p_race: String = "") -> void:
	race = p_race
	name = "Crest"
	custom_minimum_size = Vector2(34, 62)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(34, 62))
	r.position.x = (size.x - r.size.x) / 2.0
	var t := Gilt.part("pennant" if race != "" else "pennant_plain")
	GiltDraw.tex(self, t, r)
	var ic := Gilt.race_icon(race)
	if ic != null:
		GiltDraw.tex_fit(self, ic, Rect2(r.position + Vector2(9, 22), Vector2(16, 16)))
