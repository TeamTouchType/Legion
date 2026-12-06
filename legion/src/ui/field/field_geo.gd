class_name FieldGeo
extends RefCounted
## Geometry of the Gilt game field (UI redesign, owner 5 Dec 2026; design field.png and fieldlib.js `FL`).
## Every value is in the design's 1600 x 1000 frame, which is the game's base resolution: on a window of
## exactly that size the field sits where the design draws it. A wider or taller window keeps the
## sidebar pinned to the right edge and the plates to the left edge and centres the field in the room
## left between them (`origin`).

## Zone sizes: a side zone (Powers, piles) 98 x 134, a centre unit zone 134 x 134, a Trap / Spell zone
## 134 x 76, the gap between zones (10).
const SIDE_W := 98.0
const UNIT := 134.0
const TRAP_H := 76.0
const GAP := 10.0
## Column x of the left side zones (opponent's Powers, my piles), the three unit columns and the right
## side zones (opponent's piles, my Powers).
const LX := [347.0, 455.0]
const CX := [569.0, 713.0, 857.0]
const RX := [1009.0, 1117.0]
## Row y: opponent Trap row, opponent back row, opponent front row, my front row, my back row, my Trap row.
const ROW := {"ot": 34.0, "ob": 118.0, "of": 260.0, "mf": 406.0, "mb": 548.0, "mt": 690.0}
## x of the field's centre line (the hand fans about it).
const MID := 780.0
## The field token (CardWidget "board"): 94.7 x 133.9, standing in a 134 px zone.
const CARD := Vector2(94.7, 133.9)
## The face-down card lying in a Trap / Spell zone (the design's Set Card): 100 x 70, 3 px from the top.
const SET_CARD := Vector2(100, 70)
const SET_TOP := 3.0
## Corner radius of a zone.
const ZONE_R := 5.0
## Empty zone fill, its line and its icon (field.html: #0B09087a, #D4AF6A47, the icon at 18 px).
const ZONE_FILL := Color(0.043, 0.035, 0.031, 0.478)
const ZONE_LINE := Color(0.831, 0.686, 0.416, 0.278)
const ZONE_ICON := Color(0.831, 0.686, 0.416, 0.32)
const ZONE_ICON_PX := 18.0

## The sidebar: its left edge on the design frame, the panels' width and the right margin.
const SIDE_X := 1268.0
const SIDE_PANEL_W := 312.0
const SIDE_RIGHT := 20.0
## Width the sidebar takes from the right edge (it starts SIDEBAR_W from the window's right).
const SIDEBAR_W := 1600.0 - SIDE_X
## The three sidebar panels (game log, card details, turn panel): y and height on the design frame.
const LOG_Y := 20.0
const LOG_H := 232.0
const DETAILS_Y := 264.0
const DETAILS_H := 494.0
const TURN_Y := 770.0
const TURN_H := 210.0
## Gap between sidebar panels.
const SIDE_GAP := 12.0
## The darkening band under the sidebar (Rail Shade): its left edge and width.
const RAIL_X := 1256.0
const RAIL_W := 344.0

## The player plates: left edge, width, the opponent's top and my plate block's top.
const PLATE_X := 24.0
const PLATE_W := 270.0
const OPP_PLATE_Y := 24.0
const MY_BLOCK_Y := 772.0
## The top tools (rules book, menu): left edge of the pair, top, button size and gap.
const TOOLS_X := 1162.0
const TOOLS_Y := 24.0
const TOOL := 38.0
const TOOL_GAP := 8.0

## The hand: card size, card spacing, rotation step (degrees), arc (px per step from the middle), the
## centre card's top, the lift of the hovered card.
const HAND_CARD := Vector2(152.8, 216)
const HAND_SPREAD := 128.0
const HAND_ROT := 2.0
const HAND_ARC := 8.0
const HAND_TOP := 772.0
const HAND_LIFT := 26.0
## Narrowest a hand may be spaced (px between card left edges) before it is squeezed no further.
const HAND_SPREAD_MIN := 46.0


## Top-left of the design frame in a `w` x `h` window: the field moves right by half the extra width and
## down by half the extra height, so it stays centred between the plates and the sidebar.
static func origin(w: float, h: float) -> Vector2:
	return Vector2(maxf(0.0, (w - 1600.0) / 2.0), maxf(0.0, (h - 1000.0) / 2.0)).round()


## Rect of a unit zone (design frame): `mine` side, front (slot 0-2) or back (3-5) row, column slot % 3.
static func unit_rect(mine: bool, slot: int) -> Rect2:
	var front := slot < 3
	var row := ("mf" if front else "mb") if mine else ("of" if front else "ob")
	return Rect2(CX[slot % 3], ROW[row], UNIT, UNIT)


## Rect of a Trap / Spell zone (design frame).
static func trap_rect(mine: bool, slot: int) -> Rect2:
	return Rect2(CX[slot % 3], ROW["mt" if mine else "ot"], UNIT, TRAP_H)


## Rect of a Power zone (design frame): my Powers on the right (rows mf / mb), the opponent's on the left
## (rows ob / of). `cell` is the displayed (column, row) of the 2 x 2 block (GameBoardView.power_cell).
static func power_rect(mine: bool, cell: Vector2i) -> Rect2:
	var xs: Array = RX if mine else LX
	var ys := [ROW["mf"], ROW["mb"]] if mine else [ROW["ob"], ROW["of"]]
	return Rect2(xs[cell.x], ys[cell.y], SIDE_W, UNIT)


## Rect of a pile zone (design frame). My piles on the left: Draw, Extra over Spent, Exhaust (the Draw /
## Extra row nearest the centre line); the opponent's mirrored on the right: Spent, Exhaust over Draw, Extra.
static func pile_rect(mine: bool, zone: String) -> Rect2:
	var col := 0 if zone in ["draw", "spent"] else 1
	var near := zone in ["draw", "extra"]
	if mine:
		return Rect2(LX[col], ROW["mf"] if near else ROW["mb"], SIDE_W, UNIT)
	return Rect2(RX[col], ROW["of"] if near else ROW["ob"], SIDE_W, UNIT)


## The whole board block (every zone, piles and Powers included), design frame.
static func board_rect() -> Rect2:
	return Rect2(LX[0], ROW["ot"], RX[1] + SIDE_W - LX[0], ROW["mt"] + TRAP_H - ROW["ot"])


## The unit block (the three columns, both sides' unit rows), design frame: normalised board space.
static func unit_block() -> Rect2:
	return Rect2(CX[0], ROW["ob"], CX[2] + UNIT - CX[0], ROW["mb"] + UNIT - ROW["ob"])
