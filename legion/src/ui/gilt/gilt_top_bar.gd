class_name GiltTopBar
extends Control
## The app top bar of the Gilt sub-screens (giltlib `topBar`): 72 px, dark wash, a back crumb on the left
## ("< MAIN MENU"), the screen title between two diamonds in the middle (or tabs), and a right slot
## (the gem count, "Best of 3", a button). A faded gold hairline runs under it at y 72.
## Owner MM2 (7 Dec 2026): a bar that shows the gems also shows the settings cog right of them (a
## MenuCog: the cog dropdown and its sections over the screen). `left_box` holds content in place of the
## back crumb when the crumb is hidden (the main menu's profile, MM1).
## Owner B11: the crumb, the cog and the tabs look the same but take clicks from the bar's full height
## (BACK_HIT, MenuCog.HIT, TAB_HIT: extra px each side).
## Owner, 9 Dec 2026, batch 4: the menu currency is the player's gems (GemBank.total(), the gem-small art, live:
## a claim elsewhere updates every bar at once), and the back crumb's label is a bit bigger (BACK_PX).
## Owner, 11 Dec 2026, #1: "You should be able to access the gem purchase screen from any menu that has the gems in the
## top bar": the gem count of a bar that shows it takes clicks and opens the gem shop over the bar's screen
## (GemShopScreen.open_over; screen_of), which closes back to it. The main menu routes its own (MainMenu.shop_link sets
## the count's `handler`: the shop as its own screen).

signal back_pressed
signal tab_selected(index: int)

const H := 72.0
## Extra hit area around the back crumb (B11): about the bar's full height, and wider each side.
const BACK_HIT := Vector2(20, 22)
## Extra hit area around a tab (B11): the bar's height, and half the 46 px gap to the next tab.
const TAB_HIT := Vector2(22, 16)
## The back crumb's label and chevron (batch 4: "a bit bigger", were 14 / 14) and the menus' page crumbs too.
const BACK_PX := 17
const BACK_ICON_PX := 17.0
## The crumb's tracking and its left edge (MenuPage's crumb: the same, design review m15).
const BACK_TRACK := 4.0
const BACK_X := 56.0
## The gem counter: the gem-small art's size and the count's type size.
const GEM_ART := "res://assets/art/ui/gem_small.png"
const GEM_PX := 24.0
const GEM_TEXT_PX := 16
## Meta flag of a Control that is a screen of its own for the popups of the controls inside it (screen_of): a screen
## opened over another one (the gem shop, the lobby's deck builder) keeps its menu's dropdown and sections, and a gem
## shop opened from it, inside itself rather than under it.
const SCREEN_ROOT_META := &"gilt_screen_root"

var back_button: GiltButton
var title_box: HBoxContainer
var right_box: HBoxContainer
## Left slot (laid out at the crumb's place; the main menu's profile).
var left_box: HBoxContainer
## The settings cog (bars with the gem count; null otherwise).
var cog: MenuCog
var tabs: Array[GiltTab] = []


func _init(back_text: String = "Main menu", title: String = "", show_gems: bool = true) -> void:
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	name = "TopBar"
	back_button = GiltButton.new(back_text, "ghost", "chevron-left", BACK_PX)
	back_button.icon_px = BACK_ICON_PX
	back_button.caps = true
	# One crumb style with the menu pages' (design review m15): tracking, colour and the back cue.
	back_button.track = BACK_TRACK
	back_button.text_color = Gilt.PARCH
	back_button.set_meta(Sfx.BUTTON_META, "back")
	back_button.name = "Back"
	back_button.hit_margin = BACK_HIT
	back_button.pressed.connect(func(): back_pressed.emit())
	add_child(back_button)
	title_box = HBoxContainer.new()
	title_box.add_theme_constant_override("separation", 14)
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.mouse_filter = Control.MOUSE_FILTER_PASS
	title_box.name = "Title"
	add_child(title_box)
	if title != "":
		set_title(title)
	right_box = HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 20)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.mouse_filter = Control.MOUSE_FILTER_PASS
	right_box.name = "Right"
	add_child(right_box)
	left_box = HBoxContainer.new()
	left_box.add_theme_constant_override("separation", 14)
	left_box.mouse_filter = Control.MOUSE_FILTER_PASS
	left_box.name = "Left"
	add_child(left_box)
	if show_gems:
		var c := GiltTopBar.gems()
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.clickable = true   # #1 (11 Dec 2026): the gems open the gem shop over this screen
		right_box.add_child(c)
		cog = MenuCog.new()
		right_box.add_child(cog)
	resized.connect(_layout)
	left_box.minimum_size_changed.connect(_layout)
	# Re-lay out when a slot's content changes size (a gem count, a title, tabs added later).
	right_box.minimum_size_changed.connect(_layout)
	title_box.minimum_size_changed.connect(_layout)
	back_button.text = back_text
	_layout()


## The player's gem count (owner, 9 Dec 2026, batch 4: "just start counting them where the current placeholder
## gem count is"): the gem-small art and GemBank.text(GemBank.total()), kept current (GemCount).
static func gems() -> GemCount:
	return GemCount.new()


## The screen `n` belongs to, for the popups it opens (the menu's dropdown and sections, the gem shop): the nearest
## ancestor flagged SCREEN_ROOT_META, else its farthest Control ancestor below the running scene (`n` itself at worst).
static func screen_of(n: Node) -> Control:
	var scene: Node = n.get_tree().current_scene if n != null and n.is_inside_tree() else null
	var at: Node = n
	while at != null:
		if at is Control and at.has_meta(SCREEN_ROOT_META) and at != n:
			return at as Control
		var up := at.get_parent()
		if not (up is Control) or up == scene:
			break
		at = up
	return at as Control


## The gem count of the menu bars: the red gem art, then the total in Cinzel. It follows GemBank.revision, so a
## claim (a series or a campaign run paid out) shows at once on every bar.
## A `clickable` count (owner, 10 Dec 2026, batch b, #35: the main menu's gems open the gem shop) takes clicks and
## Enter / Space and emits `pressed`; hovered or focused, the count lights in pale gold and the gem brightens.
class GemCount extends HBoxContainer:
	signal pressed
	## When valid, a press calls this instead of opening the gem shop over the count's screen (the main menu's own route,
	## MainMenu.shop_link). A count inside the gem shop itself does nothing.
	var handler: Callable = Callable()
	## The count's label.
	var label: Label
	var gem: TextureRect
	var clickable := false:
		set(v):
			clickable = v
			mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
			focus_mode = Control.FOCUS_ALL if v else Control.FOCUS_NONE
	var _rev := -1
	var _tw: Tween

	func _init() -> void:
		name = "Gems"
		tooltip_text = "Gems"   # owner, 10 Dec 2026 (b), #17: the top bar's icons name themselves (shown once it takes the mouse)
		add_theme_constant_override("separation", 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.name = "Gem"
		ic.texture = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(GiltTopBar.GEM_PX, GiltTopBar.GEM_PX)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ic)
		gem = ic
		label = Gilt.heading("", GiltTopBar.GEM_TEXT_PX, Gilt.IVORY, 2.0, false)
		label.name = "Count"
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(label)
		mouse_entered.connect(func(): _light(true))
		mouse_exited.connect(func(): _light(has_focus()))
		focus_entered.connect(func(): _light(true))
		focus_exited.connect(func(): _light(false))
		refresh()

	func _light(on: bool) -> void:
		if not clickable:
			return
		if _tw != null and _tw.is_valid():
			_tw.kill()
		gem.pivot_offset = gem.size / 2.0
		_tw = create_tween()
		_tw.tween_method(_set_lit, hover_k, 1.0 if on else 0.0, UIStyle.dur(0.12 if on else 0.18))

	## Hover / focus light 0..1.
	var hover_k := 0.0

	func _set_lit(k: float) -> void:
		hover_k = k
		label.add_theme_color_override("font_color", Gilt.IVORY.lerp(Gilt.GOLD_L, k))
		gem.modulate = Color.WHITE.lerp(Color(1.25, 1.18, 1.18), k)
		gem.scale = Vector2.ONE * (1.0 + 0.1 * k)

	func _gui_input(e: InputEvent) -> void:
		if not clickable:
			return
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if Rect2(Vector2.ZERO, size).has_point(mb.position):
				activate()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			activate()
			accept_event()

	## A click (or Enter): the click sound, `pressed`, then the handler, or the gem shop over this count's screen
	## (#1, 11 Dec 2026; nothing inside the shop itself). Returns the shop opened, else null.
	func activate() -> GemShopScreen:
		if not clickable:
			return null
		Sfx.play("click_primary")
		pressed.emit()
		if handler.is_valid():
			handler.call()
			return null
		if not is_inside_tree():
			return null
		var host := GiltTopBar.screen_of(self)
		if host == null or host is GemShopScreen:
			return null
		return GemShopScreen.open_over(host)

	## Shows the current total (a no-op while GemBank.revision is unchanged).
	func refresh() -> void:
		if _rev == GemBank.revision and label.text != "":
			return
		_rev = GemBank.revision
		label.text = GemBank.text(GemBank.total())

	func _process(_dt: float) -> void:
		if _rev != GemBank.revision and not counting():
			refresh()

	var _count_tw: Tween

	## Counts the shown total from `prev` to the current total over `sec` (a purchase spending gems: the Customise
	## Card screen, 10 Dec 2026); the gem dips as it starts. Under Reduce motion the total shows at once.
	func count_from(prev: int, sec: float = 0.6) -> void:
		if _count_tw != null and _count_tw.is_valid():
			_count_tw.kill()
		_rev = GemBank.revision
		var to := GemBank.total()
		if UIStyle.reduce_motion or sec <= 0.0 or not is_inside_tree():
			label.text = GemBank.text(to)
			return
		gem.pivot_offset = gem.size / 2.0
		_count_tw = create_tween().set_parallel(true)
		_count_tw.tween_method(func(v: float): label.text = GemBank.text(int(round(v))), float(prev), float(to),
			UIStyle.dur(sec)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		gem.scale = Vector2.ONE * 0.82
		_count_tw.tween_property(gem, "scale", Vector2.ONE, UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_count_tw.chain().tween_callback(func(): _rev = -1)

	## True while count_from() is running.
	func counting() -> bool:
		return _count_tw != null and _count_tw.is_valid() and _count_tw.is_running()


func set_title(t: String) -> void:
	for c in title_box.get_children():
		c.queue_free()
	tabs.clear()
	title_box.add_child(GiltDiamond.new(8.0))
	var l := Gilt.heading(t.to_upper(), 20, Gilt.GOLD_L, 6.0)
	l.name = "TitleLabel"
	title_box.add_child(l)
	title_box.add_child(GiltDiamond.new(8.0))
	for c in title_box.get_children():
		(c as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layout.call_deferred()


## Tabs in place of the title (COLLECTION · DECKS): the active one is gold with a diamond under it.
func set_tabs(names: Array, active: int = 0) -> void:
	for c in title_box.get_children():
		c.queue_free()
	tabs.clear()
	title_box.add_theme_constant_override("separation", 46)
	for i in names.size():
		var t := GiltTab.new(String(names[i]), i == active)
		t.hit_margin = TAB_HIT
		var idx := i
		t.pressed.connect(func(): select_tab(idx); tab_selected.emit(idx))
		title_box.add_child(t)
		tabs.append(t)
	_layout.call_deferred()


func select_tab(i: int) -> void:
	for k in tabs.size():
		tabs[k].active = k == i


func _layout() -> void:
	var w := size.x
	back_button.position = Vector2(BACK_X, (H - back_button.custom_minimum_size.y) / 2.0)
	back_button.size = back_button.custom_minimum_size
	var tm := title_box.get_combined_minimum_size()
	title_box.position = Vector2((w - tm.x) / 2.0, (H - tm.y) / 2.0)
	title_box.size = tm
	var lm := left_box.get_combined_minimum_size()
	left_box.position = Vector2(48, (H - lm.y) / 2.0)
	left_box.size = lm
	var rm := right_box.get_combined_minimum_size()
	right_box.size = Vector2(maxf(300.0, rm.x), rm.y)
	right_box.position = Vector2(w - 48.0 - right_box.size.x, (H - rm.y) / 2.0)


func _draw() -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, H), Vector2(0, H)])
	var c0 := Color(0.043, 0.035, 0.031, 0.902)
	var c1 := Color(0.043, 0.035, 0.031, 0.702)
	draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))
	var g := Color(0.831, 0.686, 0.416, 0.5)
	GiltDraw.hline(self, Vector2(0, H), Vector2(size.x / 2.0, H), Color(g, 0.0), g)
	GiltDraw.hline(self, Vector2(size.x / 2.0, H), Vector2(size.x, H), g, Color(g, 0.0))
