class_name FieldGeo
extends RefCounted
## Geometry of the Gilt game field (UI redesign, owner 5 Dec 2026; re-laid out for the owner's 7 Dec feedback
## F2 / F3 / F6 / F12 / O32 / O33, design/ui-feedback-2026-12-07.md).
##
## The window splits into three columns: the left column (the player plates and the decision prompt pane
## between them, PLATE_X .. LEFT_COL_R), the field room (LEFT_COL_R .. the sidebar) and the sidebar (pinned to
## the right edge, SIDEBAR_W wide). Along the field room run, top to bottom: the tips of the opponent's
## face-down hand (OPP_TIP px peeking from the top edge), the board block and my hand (small cards at rest).
##
## The board block is authored in design units (scale 1) relative to its own top-left corner; the board is
## then scaled by `board_scale` so it uses the field room fully, with thin margins to the left column, the
## sidebar, the opponent's hand tips and my hand, and centred in that room (`board_origin`). Every zone keeps
## the card's proportions (F2 / F12): piles and Power zones are exactly a card (CARD), a Trap / Spell zone is
## exactly a card lying on its side, a unit zone is the card's height square (a Defense unit turns in it).

## The field token (CardWidget "board"): 94.7 x 142.05 at scale 1 (the card's 2:3). E2 (owner, 7 Dec 2026):
## cards a bit taller, 2:3 (94.7 x 133.9, 764:1080, before): the same width, 6% taller.
const CARD := Vector2(94.7, 142.05)
## Zone sizes at scale 1: a side zone (Powers, piles) is exactly a card (F2), a centre unit zone is a square
## as tall as a card (a Defense unit turns in it), a Trap / Spell zone is the card on its side (F12). E2 (owner,
## 7 Dec 2026): cards a bit taller, 2:3: the card's height (and the unit square) grows from 133.9 / 134.
const SIDE_W := 94.7
const SIDE_H := 142.05
const UNIT := SIDE_H
const TRAP_H := 94.7
## Gaps at scale 1: between the columns of a group (GAP), between the side columns and the unit columns
## (GROUP_GAP), between rows (ROW_GAP) and between the two players' halves (MID_GAP).
const GAP := 10.0
const GROUP_GAP := 16.0
const ROW_GAP := 8.0
const MID_GAP := 12.0
## Column x (board-local, scale 1) of the left side zones (opponent's Powers, my piles), the three unit
## columns and the right side zones (opponent's piles, my Powers).
const LX := [0.0, SIDE_W + GAP]
const CX := [2.0 * SIDE_W + GAP + GROUP_GAP, 2.0 * SIDE_W + GAP + GROUP_GAP + UNIT + GAP,
	2.0 * SIDE_W + GAP + GROUP_GAP + 2.0 * (UNIT + GAP)]
const RX := [2.0 * SIDE_W + GAP + 2.0 * GROUP_GAP + 3.0 * UNIT + 2.0 * GAP,
	3.0 * SIDE_W + 2.0 * GAP + 2.0 * GROUP_GAP + 3.0 * UNIT + 2.0 * GAP]
## Row y (board-local, scale 1): opponent Trap row, opponent back row, opponent front row, my front row, my
## back row, my Trap row.
const ROW := {
	"ot": 0.0,
	"ob": TRAP_H + ROW_GAP,
	"of": TRAP_H + 2.0 * ROW_GAP + UNIT,
	"mf": TRAP_H + 2.0 * ROW_GAP + MID_GAP + 2.0 * UNIT,
	"mb": TRAP_H + 3.0 * ROW_GAP + MID_GAP + 3.0 * UNIT,
	"mt": TRAP_H + 4.0 * ROW_GAP + MID_GAP + 4.0 * UNIT,
}
## The whole board block at scale 1 (876.95 x 801.6; E2: 852.8 x 769.4 for the 764:1080 card). The board is
## bound by the window's height, so the taller board scales a little smaller: its cards come out about as tall
## on screen as before and ~5% narrower (2:3 rather than 0.707).
const BOARD_W := 4.0 * SIDE_W + 3.0 * UNIT + 4.0 * GAP + 2.0 * GROUP_GAP
const BOARD_H := 2.0 * TRAP_H + 4.0 * UNIT + 4.0 * ROW_GAP + MID_GAP
## x of the board's centre line (board-local, scale 1): the hands fan about it.
const MID := BOARD_W / 2.0
## The face-down card lying in a Trap / Spell zone fills the zone: the card on its side (F12).
const SET_CARD := Vector2(CARD.y, CARD.x)
const SET_TOP := 0.0
## Corner radius of a zone.
const ZONE_R := 5.0
## Empty zone fill, its line and its icon (field.html: #0B09087a, #D4AF6A47, the icon at 18 px).
const ZONE_FILL := Color(0.043, 0.035, 0.031, 0.478)
const ZONE_LINE := Color(0.831, 0.686, 0.416, 0.278)
const ZONE_ICON := Color(0.831, 0.686, 0.416, 0.32)
const ZONE_ICON_PX := 18.0
## The board scale is never below this (a window is never smaller than the 1600 x 1000 base).
const SCALE_MIN := 0.8

## The sidebar (F6: a little wider than the design's 312 px panels): its left edge on the 1600 frame, the
## panels' width and the right margin.
const SIDE_X := 1244.0
const SIDE_RIGHT := 20.0
const SIDE_PANEL_W := 1600.0 - SIDE_X - SIDE_RIGHT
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
const RAIL_X := SIDE_X - 12.0
const RAIL_W := 1600.0 - RAIL_X

## The player plates: left edge, width, the opponent's top and my plate block's top.
const PLATE_X := 24.0
const PLATE_W := 270.0
const OPP_PLATE_Y := 24.0
const MY_BLOCK_Y := 772.0
## Right edge of the left column (the plates and the prompt pane): the field room starts here.
const LEFT_COL_R := PLATE_X + PLATE_W
## The top tools (rules book, menu): left edge of the pair, top, button size and gap. They keep the design's
## 22 px from the sidebar.
const TOOL := 38.0
const TOOL_GAP := 8.0
const TOOLS_X := SIDE_X - 22.0 - 2.0 * TOOL - TOOL_GAP
const TOOLS_Y := 24.0

## Thin margins round the board (screen px): to the left column and the sidebar, to the opponent's hand tips
## above and to my resting hand below.
const FIELD_SIDE_MARGIN := 14.0
const FIELD_TIP_MARGIN := 12.0
const FIELD_HAND_MARGIN := 8.0

## My hand (O32): the cards rest small (HAND_REST, the "mini" card) and a hovered card grows to HAND_HOVER (B16:
## 30% over HAND_CARD, the old hand size), rising so its foot stays HAND_HOVER_BOTTOM above the window's bottom. Resting spacing,
## rotation step (degrees), arc (px per step from the middle), the bottom margin under a resting card.
## E2 (owner, 7 Dec 2026): cards a bit taller, 2:3: both keep their widths (152.8 x 216 and 110 x 155.5 before).
const HAND_CARD := Vector2(152.8, 229.2)
const HAND_REST := Vector2(110, 165)
## Owner, 9 Dec 2026: the resting cards overlap only slightly (6 px of the 110 px card; 92 before, which hid the
## DEF shield under the next card); a hand too big to fit is squeezed (GameHandView.rest_step).
const HAND_SPREAD := 104.0
const HAND_ROT := 2.0
const HAND_ARC := 5.0
const HAND_BOTTOM := 8.0
const HAND_HOVER_BOTTOM := 8.0
## B16 (owner, 7 Dec 2026, second list): a hovered hand card grows to about 30% bigger than the old hover size
## (HAND_CARD), i.e. HAND_HOVER; the other hand cards slide sideways out of its way (GameHandView.spread_x).
const HAND_HOVER_GROW := 1.3
const HAND_HOVER := HAND_CARD * HAND_HOVER_GROW
## Top of a resting hand card on the 1000 px frame (the middle card; the others sit lower on the arc).
const HAND_TOP := 1000.0 - HAND_BOTTOM - HAND_REST.y
## Kept for callers: the old fixed hover rise (the rise is now computed per card, GameHoverController).
const HAND_LIFT := 26.0
## Narrowest a hand may be spaced (px between card left edges) before it is squeezed no further.
const HAND_SPREAD_MIN := 34.0

## The opponent's hand (F3): the same resting cards, face down and upside down, fanned about the board's
## centre line and peeking OPP_TIP px from the top edge; spacing, arc and rotation step of that fan.
const OPP_TIP := 30.0
const OPP_SPREAD := 64.0
const OPP_ARC := 2.5
const OPP_ROT := 1.6


## The field room in a `w` x `h` window: between the left column and the sidebar, the full height (the
## table art fills it, O33).
static func field_room(w: float, h: float) -> Rect2:
	return Rect2(LEFT_COL_R, 0.0, maxf(1.0, w - SIDEBAR_W - LEFT_COL_R), h)


## Top (px) of a resting middle hand card in a window `h` tall.
static func hand_top(h: float) -> float:
	return h - (1000.0 - HAND_TOP)


## The room (screen px) the board may use in a `w` x `h` window: the field room less the thin margins, from
## under the opponent's hand tips to over my resting hand.
static func board_room(w: float, h: float) -> Rect2:
	var room := field_room(w, h)
	var top := OPP_TIP + FIELD_TIP_MARGIN
	var bottom := hand_top(h) - FIELD_HAND_MARGIN
	return Rect2(room.position.x + FIELD_SIDE_MARGIN, top, room.size.x - 2.0 * FIELD_SIDE_MARGIN, bottom - top)


## The board's scale in a `w` x `h` window (O32): as large as the board room allows.
static func board_scale(w: float, h: float) -> float:
	var r := board_room(w, h)
	return maxf(SCALE_MIN, minf(r.size.x / BOARD_W, r.size.y / BOARD_H))


## Top-left (screen px) of the board block in a `w` x `h` window: centred in the board room.
static func board_origin(w: float, h: float) -> Vector2:
	var r := board_room(w, h)
	var k := board_scale(w, h)
	return (r.position + (r.size - Vector2(BOARD_W, BOARD_H) * k) / 2.0).round()


## Rect of a unit zone (board-local, scale 1): `mine` side, front (slot 0-2) or back (3-5) row, column slot % 3.
static func unit_rect(mine: bool, slot: int) -> Rect2:
	var front := slot < 3
	var row := ("mf" if front else "mb") if mine else ("of" if front else "ob")
	return Rect2(CX[slot % 3], ROW[row], UNIT, UNIT)


## Rect of a Trap / Spell zone (board-local, scale 1).
static func trap_rect(mine: bool, slot: int) -> Rect2:
	return Rect2(CX[slot % 3], ROW["mt" if mine else "ot"], UNIT, TRAP_H)


## A side zone (exactly a card) in column x `x` beside the unit row starting at `row_y` (centred on the row).
static func _side(x: float, row_y: float) -> Rect2:
	return Rect2(x, row_y + (UNIT - SIDE_H) / 2.0, SIDE_W, SIDE_H)


## Rect of a Power zone (board-local, scale 1): my Powers on the right (rows mf / mb), the opponent's on the
## left (rows ob / of). `cell` is the displayed (column, row) of the 2 x 2 block (GameBoardView.power_cell).
static func power_rect(mine: bool, cell: Vector2i) -> Rect2:
	var xs: Array = RX if mine else LX
	var ys := [ROW["mf"], ROW["mb"]] if mine else [ROW["ob"], ROW["of"]]
	return _side(xs[cell.x], ys[cell.y])


## Rect of a pile zone (board-local, scale 1). My piles on the left: Draw, Extra over Spent, Exhaust (the Draw
## / Extra row nearest the centre line); the opponent's mirrored on the right: Spent, Exhaust over Draw, Extra.
static func pile_rect(mine: bool, zone: String) -> Rect2:
	var col := 0 if zone in ["draw", "spent"] else 1
	var near := zone in ["draw", "extra"]
	if mine:
		return _side(LX[col], ROW["mf"] if near else ROW["mb"])
	return _side(RX[col], ROW["of"] if near else ROW["ob"])


## The whole board block (every zone, piles and Powers included), board-local, scale 1.
static func board_rect() -> Rect2:
	return Rect2(0.0, 0.0, BOARD_W, BOARD_H)


## The unit block (the three columns, both sides' unit rows), board-local, scale 1.
static func unit_block() -> Rect2:
	return Rect2(CX[0], ROW["ob"], CX[2] + UNIT - CX[0], ROW["mb"] + UNIT - ROW["ob"])
