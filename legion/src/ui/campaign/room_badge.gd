class_name RoomBadge
extends Control
## A campaign room's round badge (a dark disc, a coloured ring and the kind's icon), and what each kind of room looks
## like: its icon, its colour and the card back of the rooms with no enemy deck. Used by the map and the History page.

## The opening draft's node is a kind of its own; its three cards stand for the draft everywhere.
const DRAFT_KIND := "draft"
const DRAFT_ICON := "cards-fan"
## The icon of each kind of room (Lucide).
const KIND_ICON := {"combat": "swords", "elite": "skull", "unknown": "circle-help", "rest": "flame-kindling",
	"boss": "skull-crossbones", "draft": DRAFT_ICON}
const KIND_COL := {"combat": Color("e6c886"), "elite": Color("e0605a"), "unknown": Color("c9a6f5"), "rest": Color("f0a85a"), "boss": Color("e0605a"),
	"draft": Color("e6c886")}
## The card backs of the rooms with no enemy deck.
const BACK_ART := {"unknown": "res://assets/art/campaign/question_back.png", "rest": "res://assets/art/campaign/rest_back.png"}
## The icon's share of the badge's diameter. The boss's mark is drawn larger; the draft's three-card fan is wide and
## short (it fills half its height), so it needs more to read the same.
const KIND_ICON_K := 0.5
const DRAFT_ICON_K := 0.66
const BOSS_ICON_K := 0.68

var icon_name := ""
var col := Color.WHITE
## The icon's share of the badge's diameter.
var icon_k := 0.5


func _init(p_icon: String, p_col: Color, px: float, p_icon_k: float = 0.5) -> void:
	icon_name = p_icon
	col = p_col
	icon_k = p_icon_k
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := minf(size.x, size.y) / 2.0
	var cc := size / 2.0
	draw_circle(cc, r, Color("0d0b0a"), true, -1.0, true)
	draw_arc(cc, r - 0.5, 0.0, TAU, 40, col, 1.0, true)
	var ic := Gilt.icon(icon_name)
	if ic != null:
		var s := r * 2.0 * icon_k
		draw_texture_rect(ic, Rect2(cc - Vector2(s, s) / 2.0, Vector2(s, s)), false, col)


## The icon's share of a badge for room kind `kind`.
static func kind_icon_k(kind: String) -> float:
	match kind:
		"boss":
			return BOSS_ICON_K
		DRAFT_KIND:
			return DRAFT_ICON_K
	return KIND_ICON_K
