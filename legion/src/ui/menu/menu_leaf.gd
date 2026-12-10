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

## The panel rect in the 1600x1000 frame (in `centred` mode only its size counts).
var rect := Rect2()
## Owner, 10 Dec 2026 (b), #21: a section shown over a whole screen (Settings, Credits, Customisation,
## Statistics, Saved games) sits in the middle of that screen, whatever its size, instead of at `rect`'s design
## position. With `fit_height` its height follows its content as laid out with the screen's theme (no taller than
## `rect`): a panel measured before it entered the tree (the default theme's smaller fonts) was placed for a
## shorter panel and then grew downwards, off centre (the campaign map's Settings sat 80 px low).
var centred := false
var fit_height := false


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


## Centres the panel on the screen it opens over (#21), its height fitted to its content when `fit` (see
## `centred`). Re-placed whenever the content's size or the screen's changes.
func centre(fit: bool = false) -> void:
	centred = true
	fit_height = fit
	if not panel.minimum_size_changed.is_connected(_place):
		panel.minimum_size_changed.connect(_place)
	_place()


func _place() -> void:
	if not centred:
		super()
		return
	var h := rect.size.y
	if fit_height:
		h = minf(rect.size.y, ceilf(panel.get_combined_minimum_size().y))
	panel_size = Vector2(rect.size.x, h)
	var room := size if size.x > 0.0 and size.y > 0.0 else Vector2(1600, 1000)
	panel.position = ((room - panel_size) / 2.0).round()
	panel.size = panel_size
	panel.pivot_offset = panel_size / 2.0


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
