class_name MenuLeaf
extends GiltModal
## A menu screen's content panel (settings, customisation, statistics, a page's panel): the Gilt modal at its design rect,
## with no dim scrim and no hold on the rest of the screen. Its close button and Esc go through the menu
## (`close_requested`), so the menu always knows which panel is shown; the menu retires the panel with its own fade.
##
##   var leaf := MenuLeaf.make("settings")
##   leaf.body.add_child(form)
##   leaf.close_requested.connect(menu.step_back)

## The close button was pressed.
signal close_requested

## The menu's panels: target -> [title, design rect in the 1600 x 1000 frame]. A page's panel is titled by what it does,
## never by the page's own title above it. Where a panel fits its content, the rect's height is only its limit.
const PANELS := {
	"settings": ["Settings", Rect2(620, 160, 920, 680)],
	"credits": ["Credits", Rect2(620, 160, 920, 680)],
	"customisation": ["Customisation", Rect2(620, 70, 920, 860)],
	"saves": ["Saved games", Rect2(690, 150, 780, 700)],
	"host_online": ["Lobby", Rect2(410, 192, 780, 647)],
	"bot": ["New series", Rect2(410, 192, 780, 647)],
	"tutorial": ["Lessons", Rect2(410, 192, 780, 675)],
	"campaign": ["New campaign", Rect2(520, 330, 560, 200)],
}
## The panels of a menu page: a centred title with no rule under it and no close button (Esc and the crumb go back).
const PAGE_PANELS := ["host_online", "bot", "tutorial", "campaign"]
## Primary start buttons (host-game.png "Host Lobby").
const START_SIZE := Vector2(300, 57)

## The panel rect in the 1600x1000 frame (in `centred` mode only its size counts).
var rect := Rect2()
## The panel sits in the middle of the screen it opens over, whatever its size, instead of at `rect`'s design position.
## With `fit_height` its height follows its content as laid out with the screen's theme (no taller than `rect`): measured
## before it enters the tree, the default theme's smaller fonts would give it a shorter panel that then grows off centre.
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


## The empty panel of `target` (a PANELS key).
static func make(target: String) -> MenuLeaf:
	var leaf := MenuLeaf.new()
	leaf.dress(target)
	return leaf


## Gives the panel the name, title, rect and head of `target` (a PANELS key).
func dress(target: String) -> void:
	name = "Leaf_" + target
	set_title(String(PANELS[target][0]))
	set_rect(PANELS[target][1])
	if target in PAGE_PANELS:
		rule.visible = false
		center_head()


## Moves / resizes the panel (a leaf that fits its content, e.g. the statistics).
func set_rect(r: Rect2) -> void:
	rect = r
	panel_pos = r.position
	panel_size = r.size
	_place()


## Fits the panel's height to its content, its top kept.
func fit_content() -> void:
	set_rect(Rect2(rect.position, Vector2(rect.size.x, ceilf(panel.get_combined_minimum_size().y))))


## Centres the panel on the screen it opens over, its height fitted to its content when `fit` (see `centred`). Re-placed
## whenever the content's size or the screen's changes.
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


## Fades `old` (a panel, or the holder of one) out where it stands and frees it; it takes no more clicks or keys.
static func fade_away(old: Control) -> void:
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in old.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.propagate_call("set_process_input", [false])
	old.propagate_call("set_process_unhandled_input", [false])
	UIStyle.fade_free(old, 0.12)


## A labelled field of a panel: the italic gold label over its control.
static func field(label: String, ctl: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Field_" + label.replace(" ", "")
	v.add_theme_constant_override("separation", 8)
	v.add_child(Gilt.eyebrow(label.to_upper(), 13, Gilt.GOLD, 4.0))
	v.add_child(ctl)
	return v


## The panel's start banner, centred in the footer; Enter presses it. `fn` runs on a press, unless it is disabled.
func add_start(text: String, fn: Callable) -> GiltButton:
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := GiltButton.new(text, "primary")
	b.name = "Start"
	EnterKey.flag(b)
	b.custom_minimum_size = START_SIZE
	b.set_meta(Sfx.FAMILY_META, "primary")
	b.pressed.connect(func():
		if not b.disabled:   # a disabled button's pressed may still be emitted from code
			fn.call())
	footer.add_child(b)
	return b


## Esc is the menu's (Main forwards it to MainMenu.step_back).
func _unhandled_input(_e: InputEvent) -> void:
	pass
