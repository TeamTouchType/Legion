class_name GiltChips
extends RefCounted
## Factories for the small round/hex toggles of the filter bars and headers.


## Round icon button (36 px circle, dark fill, thin gold line): the modal close (x), avatars, add.
static func round_button(icon_name: String = "x", px: float = 36.0, icon_px: float = 16.0) -> GiltRoundButton:
	return GiltRoundButton.new(icon_name, px, icon_px)


## Square icon button (40 px, dark box with thin gold line): the field's rules and menu buttons.
static func square_button(icon_name: String, px: float = 40.0, icon_px: float = 18.0) -> GiltRoundButton:
	var b := GiltRoundButton.new(icon_name, px, icon_px)
	b.square = true
	return b
