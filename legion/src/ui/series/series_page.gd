class_name SeriesPage
extends Control
## The host of every series screen around the games (UI redesign, owner 5 Dec 2026): GameSeriesOverlay
## renders the series stages into it.
##
## Two looks:
## - "page": a full-screen Gilt page (deck choice, the pre-series draft, the rewards between games): the
##   leather GiltBackdrop("page"), a GiltTopBar (the page title between diamonds; at the right, online, the
##   chat / spectators tools and the settings cog, which opens the in-game menu as Escape does: leave the
##   series, the lobby, settings; owner, 6 Dec 2026, P16: no "< Leave series" crumb, no "Best of n") and
##   `content`, a layer in which the stage lays its panels out in design coordinates.
## - "modal": a framed Gilt panel (`modal_box` inside it) over the dimmed field (who goes first, the series
##   result), centred on the whole window (O2, owner 7 Dec 2026: the page fills the screen, never the field's
##   rect between the side panels); the overlay's full-window dim lies under it.
##
## Everything sits in `frame`, which is never smaller than the 1600 x 1000 design: in a smaller rect the
## frame is laid out at the design size and scaled down to fit (the game's stretch mode keeps the real
## window at least that large, so in play the scale is 1).

## The menu button at the top right was pressed (the overlay opens the in-game menu).
signal menu_pressed
## The modal's round close button was pressed (the series result; owner, 11 Dec 2026, group M).
signal close_pressed

const DESIGN := Vector2(1600, 1000)
const TOP_H := 72.0
## The settings cog's icon size (the main menu's cog).
const COG_PX := 20.0
## The menu button's icon (owner, 10 Dec 2026, batch b #38: a burger in place of the settings cog; it opens the
## in-game menu) and its tooltip (batch b #17).
const MENU_ICON := "menu"
const MENU_TIP := "Menu"
## The gap between the top bar's icons (owner, 10 Dec 2026: the map, deck, appendix and cog evenly spaced; the
## campaign map's bar uses it too).
const TOOL_GAP := 18

var mode := "page"
var backdrop: GiltBackdrop
var frame: Control
var top_bar: GiltTopBar
## The page's stage layer (full frame; children placed by the stage).
var content: Control
## Modal look: the framed panel and its content column.
var modal_panel: GiltPanel
var modal_box: VBoxContainer
## Right end of the top bar: online, the chat / spectators buttons; then the settings cog.
var tools: HBoxContainer
var cog: GiltIconButton
## Modal look: the round close button at the panel's top right (GiltModal's), shown by `show_close` (the series
## result only: owner, 11 Dec 2026, group M, "you should be able to close the modal so that you can view the final
## game board"). Outside the panel's layout, so the centred column under it stays centred.
var close_button: GiltRoundButton
var modal_width := 640.0
var _tw: Tween


func _init() -> void:
	name = "SeriesPage"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	EnterKey.scope(self)   # owner, 14 Dec 2026 (#21): Enter presses the stage's main button (EnterKey.flag)
	backdrop = GiltBackdrop.new("page")
	backdrop.name = "Backdrop"
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = Control.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	content = Control.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(content)
	top_bar = GiltTopBar.new("", "", false)
	top_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# P16: no back crumb (Leave series lives in the cog's menu).
	top_bar.back_button.visible = false
	top_bar.back_button.disabled = true
	frame.add_child(top_bar)
	tools = HBoxContainer.new()
	tools.name = "Tools"
	tools.add_theme_constant_override("separation", TOOL_GAP)
	tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.right_box.add_child(tools)
	# The tools and the cog the same distance apart as the tools themselves.
	top_bar.right_box.add_theme_constant_override("separation", TOOL_GAP)
	cog = GiltIconButton.new(MENU_ICON, COG_PX)
	cog.ringed = true   # #24 (owner, 11 Dec 2026): the top bars' icons sit in the round container
	cog.name = "SettingsCog"
	cog.tooltip_text = MENU_TIP
	cog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cog.pressed.connect(func(): menu_pressed.emit())
	top_bar.right_box.add_child(cog)
	modal_panel = GiltPanel.new(Vector4(40, 34, 40, 34))
	GiltPanel.modal_style(modal_panel)
	modal_panel.name = "ModalPanel"
	frame.add_child(modal_panel)
	modal_box = VBoxContainer.new()
	modal_box.name = "ModalBox"
	modal_box.add_theme_constant_override("separation", 18)
	modal_panel.add_child(modal_box)
	close_button = GiltChips.round_button("x")
	close_button.name = "Close"
	close_button.tooltip_text = "Close"
	close_button.visible = false
	close_button.set_meta(Sfx.BUTTON_META, "back")   # as every modal's close button (GameMenu.modal_head, MenuLeaf)
	close_button.pressed.connect(func(): close_pressed.emit())
	# Outside the panel's layout, and AFTER its content (#17, owner 14 Dec 2026: "the close button ... does not work, no
	# cursor pointer"): Controls take the pointer in tree order, so in front of the content (INTERNAL_MODE_FRONT) the
	# column filling the panel (ModalBox, a PASS container) took every hover and click over the button.
	modal_panel.add_child(close_button, false, Node.INTERNAL_MODE_BACK)
	modal_panel.minimum_size_changed.connect(place_modal)
	resized.connect(_fit)
	set_mode("page")


## "page" or "modal" (see the class doc).
func set_mode(m: String) -> void:
	mode = m
	var page := m == "page"
	backdrop.visible = page
	top_bar.visible = page
	content.visible = page
	modal_panel.visible = not page
	# Modal: the overlay's dim under the page takes the clicks around the panel (it lets the field's top
	# strip buttons through); the page itself only holds the panel.
	mouse_filter = Control.MOUSE_FILTER_STOP if page else Control.MOUSE_FILTER_IGNORE
	_fit()


## Shows or hides the modal's round close button (`on`).
func show_close(on: bool) -> void:
	close_button.visible = on
	_place_close()


## The close button at the modal panel's top right, inside its padding (where GiltModal's head puts it).
func _place_close() -> void:
	if close_button == null or modal_panel == null:
		return
	close_button.reset_size()
	var pad := modal_panel.padding
	close_button.position = Vector2(modal_panel.size.x - pad.z - close_button.size.x, pad.y).round()


## The top bar's title (between diamonds).
func set_top(title: String) -> void:
	top_bar.set_title(title)


## The frame's size in design pixels (at least 1600 x 1000).
func frame_size() -> Vector2:
	return frame.size


## Empties the page's stage layer and the modal column.
func clear() -> void:
	for host in [content, modal_box]:
		for c in (host as Node).get_children():
			(host as Node).remove_child(c)
			c.queue_free()


## Fades the page in (opening a stage); instant under reduce motion.
func appear() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_tw = create_tween()
	_tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.22)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var k := minf(1.0, minf(size.x / DESIGN.x, size.y / DESIGN.y))
	frame.scale = Vector2(k, k)
	frame.position = Vector2.ZERO
	frame.size = (size / k).floor()
	content.position = Vector2.ZERO
	content.size = frame.size
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(frame.size.x, TOP_H)
	place_modal()


## Centres the modal panel in the frame (the whole window, O2) at `modal_width`, as tall as its content.
func place_modal() -> void:
	if modal_panel == null or not modal_panel.visible:
		return
	var h := modal_panel.get_combined_minimum_size().y
	var w := minf(modal_width, frame.size.x - 80.0)
	modal_panel.size = Vector2(w, h)
	modal_panel.position = ((frame.size - Vector2(w, h)) / 2.0).round()
	_place_close()


## RW2 (owner, 7 Dec 2026): gives every word-wrapping Label under `root` that has no width of its own a minimum
## width of `w`, so the content measures its real height from the first frame. Before its container has laid it
## out a wrapping label is 0 px wide, wraps after every word and asks for many times its height: the modal sized
## from it ("Waiting for <opponent> to ready up") was very tall for one frame.
static func set_wrap_width(root: Node, w: float) -> void:
	for l in root.find_children("*", "Label", true, false):
		var lab := l as Label
		if lab.autowrap_mode != TextServer.AUTOWRAP_OFF and lab.custom_minimum_size.x <= 0.0:
			lab.custom_minimum_size.x = w
