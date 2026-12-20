@abstract
class_name FxHost
extends Control
## What FxPlayer and its parts need from the screen they play on. GameScreen is the host; every member is declared here
## so a renamed one stops the project from loading instead of silently turning an effect off.

## Latest redacted series view.
var view: Dictionary = {}
## Match view (may be the finished game between games).
var mv: Dictionary = {}
## Layer effects are drawn on.
var fx_layer: Control
## Layer of phase banners.
var banner_layer: Control
## The play field rect (set by layout).
var play_area: Rect2 = Rect2()


## My seat index in the match.
@abstract func me() -> int
## True when this screen only watches the match.
@abstract func is_spectator() -> bool
## Slot item {zone_node, bg, holder, widget, ...} of player p's zone slot, or {}.
@abstract func fx_slot_item(p: int, zone: String, slot: int) -> Dictionary
## Global rect of the card box in player p's zone slot (empty when there is no such slot).
@abstract func fx_slot_global_rect(p: int, zone: String, slot: int) -> Rect2
## Player p's plate.
@abstract func plate_of(p: int) -> PlayerPlate
## Global point cards fly to/from for player p's hand.
@abstract func hand_anchor(p: int) -> Vector2
## Global point cards fly to/from for player p's pile `zone`.
@abstract func pile_anchor(p: int, zone: String) -> Vector2
## Centre of a player's unit block (direct-attack animations aim here).
@abstract func side_center(p: int) -> Vector2
## Global rect of the play area.
@abstract func board_global_rect() -> Rect2
## How many times its scale-1 size the field draws a card.
@abstract func field_scale() -> float
## The card back player p's face-down cards show ("" = the local player's own).
@abstract func card_back_of(p: int) -> String
## Cards that left my hand in the last render, [{c: global centre, v: card view}].
@abstract func gone_hand_cards() -> Array
## The nodes a camera shake moves.
@abstract func camera_nodes() -> Array
## The victory / defeat presentation is over: shows the result held back for it.
@abstract func show_result() -> void


## The layer over the whole window (banners, spotlights, flashes), or the effects layer while there is none.
func top_layer() -> Control:
	return banner_layer if banner_layer != null else fx_layer
