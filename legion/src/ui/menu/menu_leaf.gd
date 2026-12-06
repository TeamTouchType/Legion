class_name MenuLeaf
extends GiltModal
## A menu screen's content panel (settings.png, customisation.png, statistics.png, host-game.png): the
## Gilt modal at its design rect beside the side nav, with no dim scrim and no hold on the rest of the
## screen (the nav stays live). Its close button and Esc go through the menu (`close_requested`), so
## the menu always knows which panel is shown; the menu retires the panel with its own fade.
##
##   var leaf := MenuLeaf.new("Options · This device", "Settings", Rect2(620, 160, 920, 680))
##   leaf.body.add_child(form)
##   leaf.close_requested.connect(menu.step_back)

## The close button (or a footer Close / Cancel wired to it) was pressed.
signal close_requested

## The panel rect in the 1600x1000 frame.
var rect := Rect2()


func _init(p_eyebrow: String = "", p_title: String = "", p_rect: Rect2 = Rect2(620, 160, 920, 680),
		p_sub: String = "") -> void:
	super(p_eyebrow, p_title, p_rect.size, true, p_sub)
	name = "MenuLeaf"
	rect = p_rect
	panel_pos = p_rect.position
	scrim = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_button.pressed.disconnect(close)
	close_button.pressed.connect(func(): close_requested.emit())
	close_button.set_meta(Sfx.BUTTON_META, "back")


## Moves / resizes the panel (a leaf that fits its content, e.g. the statistics).
func set_rect(r: Rect2) -> void:
	rect = r
	panel_pos = r.position
	panel_size = r.size
	_place()


## A secondary footer button that asks the menu to close the panel ("Close", "Cancel").
func add_close(text: String = "Close") -> GiltButton:
	var b := GiltButton.new(text, "secondary")
	b.name = text.replace(" ", "")
	b.set_meta(Sfx.BUTTON_META, "back")
	b.pressed.connect(func(): close_requested.emit())
	footer.add_child(b)
	return b


## A flexible gap in the footer (left content, then the buttons at the right).
func add_footer_spacer() -> Control:
	var s := Control.new()
	s.name = "Spacer"
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(s)
	return s


## Esc is the menu's (Main forwards it to MainMenu.step_back).
func _unhandled_input(_e: InputEvent) -> void:
	pass
