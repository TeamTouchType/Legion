class_name GiltChips
extends RefCounted
## Factories for the small round/hex toggles of the filter bars and headers.


## Round type toggle (36 px): the dark type ring with the type's icon; dims to 55% when off, glows in the
## type colour when on (card list / deck builder Type filter).
static func type_chip(type_name: String, on: bool = false, px: float = 36.0) -> GiltToggleChip:
	var c := GiltToggleChip.new(px, px)
	c.style = "type"
	c.type_name = type_name
	c.button_pressed = on
	return c


## Hex cost toggle (30x35): the gold cost gem with the cost in dark Cinzel; dims to 50% when off.
static func cost_chip(label: String, on: bool = false) -> GiltToggleChip:
	var c := GiltToggleChip.new(30.0, 35.0)
	c.style = "cost"
	c.label = label
	c.button_pressed = on
	return c


## Round icon button (36 px circle, dark fill, thin gold line): the modal close (x), avatars, add.
static func round_button(icon_name: String = "x", px: float = 36.0, icon_px: float = 16.0) -> GiltRoundButton:
	return GiltRoundButton.new(icon_name, px, icon_px)


## Square icon button (40 px, dark box with thin gold line): the field's rules and menu buttons.
static func square_button(icon_name: String, px: float = 40.0, icon_px: float = 18.0) -> GiltRoundButton:
	var b := GiltRoundButton.new(icon_name, px, icon_px)
	b.square = true
	return b
