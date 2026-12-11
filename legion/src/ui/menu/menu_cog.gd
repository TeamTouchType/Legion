class_name MenuCog
extends GiltIconButton
## The menu button of every menu screen's top bar (owner, 10 Dec 2026 (b), #38: the three-line menu "burger", gilt
## menu.svg, in place of the settings cog; its tooltip names it, #17). Formerly the settings cog (owner MM2, 7 Dec 2026): the main menu, its pages (Play,
## Online, Host Game, Join Game, Versus Bot, Tutorial) and the Gilt sub-screens with a GiltTopBar (cards,
## decks, deck builder). It opens the small cog dropdown (MENU_ITEMS: Settings, Main menu, Quit to desktop (#4 and group N,
## 11 Dec 2026: Credits moved to a button at the foot of Settings, SECTION_PARENT); owner, 9 Dec 2026, batch 4:
## Customisation and Statistics moved to the main menu's profile chooser, ProfileMenu). The main menu routes the choice through its own content area (`handler`); anywhere else the
## cog opens the chosen section itself, centred over the dimmed screen (SectionHost), and Esc, the close
## button or Close bring the screen back exactly as it was. Owner O30: the cog stays lit while its
## dropdown is open.
##
##   var cog := MenuCog.new()          # standalone: opens its sections over its screen
##   cog.handler = my_menu.toggle_cog  # or: the menu decides what a press does

## The cog's dropdown's sections (owner M5; batch 4: no Customisation or Statistics, they open from the profile; owner,
## 11 Dec 2026, group N: no Credits, it opens from the foot of Settings): [label, target, icon].
const ITEMS := [["Settings", "settings", "settings"]]
## Main menu (owner, 11 Dec 2026, group N: "instead of credits we should have a return to menu button"): the in-game
## menu's and the campaign map's wording and icon. Not offered on the main menu's own front page (MainMenu.cog_items).
const MAIN_MENU_ITEM := ["Main menu", "main_menu", "log-out"]
## Quit to desktop (owner, 11 Dec 2026, #4: "The menu button top right of the menu screens should always have the quit
## to desktop option in it"): the in-game menu's and the campaign map's wording and icon.
const QUIT_ITEM := ["Quit to desktop", "quit", "x"]
## The rows of every menu screen's dropdown (#4, group N): the sections, Main menu, then Quit to desktop.
const MENU_ITEMS := ITEMS + [MAIN_MENU_ITEM, QUIT_ITEM]
## The section a section's close goes back to (group N, 11 Dec 2026): Credits opens from Settings' foot and its close
## (the x, Esc) brings Settings back, on the main menu and over any other screen.
const SECTION_PARENT := {"credits": "settings"}
## The dropdown's width with Quit to desktop in it (the campaign map's menu's: the label has the same air as the others).
const MENU_W := 270.0
## Name of Settings' Credits button (group N).
const CREDITS_BUTTON := "CreditsButton"
## Icon size of the button (the main menu's).
const PX := 20.0
## The button's icon (#38: the burger; was "settings") and its tooltip (#17).
const ICON := "menu"
const TIP := "Menu"
## Extra click / hover area around the 28 px cog (owner B11): it looks the same, takes 56 x 64.
const HIT := Vector2(14, 18)

## When valid, a press calls this instead of opening the cog's own dropdown (the main menu).
var handler: Callable = Callable()
## The open dropdown (else null).
var dropdown: GiltDropdown
## The section shown over the screen (standalone), else null.
var section: SectionHost
## When valid, Quit to desktop calls this instead of quitting (tests).
var quit_action: Callable = Callable()
## When valid, Main menu calls this instead of asking Main (tests).
var menu_action: Callable = Callable()


func _init() -> void:
	super(ICON, PX)
	ringed = true   # #24 (owner, 11 Dec 2026): the round container of the top bars' icons
	name = "SettingsGear"
	tooltip_text = TIP
	hit_margin = HIT
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if handler.is_valid():
		handler.call()
	else:
		toggle_menu()


## Opens the dropdown under the cog (or closes it when open). Choosing a row opens its section.
func toggle_menu() -> void:
	if menu_open():
		dropdown.close()
		return
	dropdown = GiltDropdown.new(MENU_ITEMS)
	dropdown.name = "CogMenu"
	MenuCog.widen(dropdown)
	dropdown.chosen.connect(choose)
	dropdown.open_at(_screen(), get_global_rect() if is_inside_tree() else Rect2(1520, 22, 28, 28), self)


## Gives dropdown `dd` (before it opens) the width that fits Quit to desktop: MENU_W.
static func widen(dd: GiltDropdown) -> void:
	dd.panel.size.x = MENU_W
	for row in dd.rows:
		(row as Control).custom_minimum_size.x = MENU_W - GiltDropdown.PAD * 2.0


## Acts on dropdown row `id`: Quit to desktop (#4), Main menu (group N), else its section over the screen.
func choose(id: String) -> void:
	if id == "quit":
		quit_to_desktop()
	elif id == String(MAIN_MENU_ITEM[1]):
		return_to_menu()
	else:
		open_section(id)


## Quit to desktop (#4): a screen that could lose work asks first (the nearest ancestor with `guard_quit(proceed)`: the
## deck builder's unsaved-changes question), then the game quits as the window's close button does (Main's
## quit_to_desktop: a live online series asks and is forfeited; a campaign run's gems are banked).
func quit_to_desktop() -> void:
	var go := func() -> void:
		if quit_action.is_valid():
			quit_action.call()
			return
		if not is_inside_tree():
			return
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("quit_to_desktop"):
			scene.call("quit_to_desktop")
		else:
			get_tree().quit()
	_guarded(go)


## Main menu (owner, 11 Dec 2026, group N): the same guard as Quit to desktop first (the deck builder's unsaved-changes
## question: discarding is what leaving costs either way), then Main takes the player to the main menu's front page the
## way the screen's own way back does (Main.return_to_menu: a live series asks the in-game menu's question, the campaign
## map leaves with its run saved, a menu page goes to the front page, any other screen as its Back to the main menu).
func return_to_menu() -> void:
	_guarded(func() -> void:
		if menu_action.is_valid():
			menu_action.call()
			return
		if not is_inside_tree():
			return
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("return_to_menu"):
			scene.call("return_to_menu"))


## Runs `go` once the nearest ancestor with `guard_quit(proceed)` lets it (at once when there is none).
func _guarded(go: Callable) -> void:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("guard_quit"):
			n.call("guard_quit", go)
			return
		n = n.get_parent()
	go.call()


## True while the dropdown is open.
func menu_open() -> bool:
	return dropdown != null and is_instance_valid(dropdown) and dropdown.is_open()


## True while a section is shown over the screen (until it starts closing).
func section_open() -> bool:
	return section != null and is_instance_valid(section) and not section.is_closing()


## Shows section `id` (an ITEMS target) centred over the dimmed screen.
func open_section(id: String) -> void:
	if section_open():
		section.close()
	var host := SectionHost.new()
	var panel := MenuCog.build_section(id, host)
	if panel == null:
		host.free()
		return
	section = host
	host.section_id = id
	host.show_panel(_screen(), panel)


## The screen the cog's popups go over: its farthest Control ancestor below the running scene, or the screen opened over
## another one it is in (GiltTopBar.screen_of: the gem shop, the lobby's deck builder).
func _screen() -> Control:
	return GiltTopBar.screen_of(self)


## The panel of cog section `target` (null for an unknown one): Settings (the device settings),
## Customisation (tables and card backs; Preview table opens over
## `preview_host`), Statistics (a StatsDialog) and Credits. Shared by the main menu (its cog, and its profile
## chooser's Customisation and Statistics) and the standalone cog.
static func build_section(target: String, preview_host: Node) -> Control:
	var leaf: MenuLeaf
	match target:
		"settings":
			leaf = MainMenu._leaf(target)
			var form := SettingsForm.new()
			form.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(form)
			var d := GiltButton.new("Defaults", "secondary", "rotate-ccw")
			d.name = "Defaults"
			d.pressed.connect(form.reset_defaults)
			leaf.footer.add_child(d)
			# Credits (owner, 11 Dec 2026, group N: "the credits button should be added to the bottom of the settings
			# modal"): beside Defaults, the pair centred; it opens Credits in Settings' place (open_credits).
			var cr := GiltButton.new("Credits", "secondary", "scroll")
			cr.name = CREDITS_BUTTON
			cr.pressed.connect(MenuCog.open_credits.bind(cr))
			leaf.footer.add_child(cr)
			leaf.footer.alignment = BoxContainer.ALIGNMENT_CENTER
			# The pair shares one width (as the confirm dialogs' pairs, #39), measured once laid out with the theme.
			leaf.footer.sort_children.connect(func() -> void:
				var w := maxf(d.get_combined_minimum_size().x, cr.get_combined_minimum_size().x)
				if d.custom_minimum_size.x != w or cr.custom_minimum_size.x != w:
					d.custom_minimum_size.x = w
					cr.custom_minimum_size.x = w)
			# No footer Close (owner, 9 Dec 2026, batch 4: "settings bottom close button should be removed"): the
			# head's round close button (and Esc) close it, as the in-game Settings plate.
			# Design review m10: the panel fits its rows (no dead space above Defaults); #21: centred on its screen.
			MenuCog.fit_leaf(leaf)
		"customisation":
			leaf = MainMenu._leaf(target)
			var cp := CustomisationPanel.new()
			cp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(cp)
			MainMenu._fit_customisation(leaf, cp)
			leaf.centre()
			# Batch 4 (design review M5): the × closes it; Preview table, alone, is centred.
			var pv := GiltButton.new("Preview table", "secondary", "eye")
			pv.name = "PreviewTable"
			pv.pressed.connect(func(): TablePreview.new().open(preview_host))
			leaf.footer.add_child(pv)
		"credits":
			leaf = MainMenu._leaf(target)
			var cv := MainMenu.credits_view()
			cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(cv)
			leaf.centre()
			# Batch 4 (design review M5): no footer; the × closes it.
		"stats":
			var sd := StatsDialog.make()
			sd.leaf.set_eyebrow("")   # it was Decks > Statistics; a menu section (owner M5; batch 4: from the profile)
			sd.leaf.centre()   # #21: centred on the screen it opens over
			return sd
		_:
			return null
	return leaf


## Opens Credits from Settings' Credits button `from` (group N, 11 Dec 2026): on the main menu through its content area
## (MainMenu.pick), over any other screen in Settings' place in the same SectionHost. Its close brings Settings back
## (SECTION_PARENT).
static func open_credits(from: Node) -> void:
	var n: Node = from.get_parent() if from != null else null
	while n != null:
		if n is MainMenu:
			(n as MainMenu).pick("credits")
			return
		if n is SectionHost:
			(n as SectionHost).swap("credits")
			return
		n = n.get_parent()


## Fits `leaf`'s height to its content (no taller than its design rect) and centres it on the screen it opens over
## (#21: measured once laid out with that screen's theme, MenuLeaf.centre).
static func fit_leaf(leaf: MenuLeaf) -> void:
	leaf.centre(true)


## A cog section over a screen that is not the main menu: the dim scrim (it takes every click), the
## panel centred on the screen (#21), Esc / close / Close to leave; fades in and out.
class SectionHost extends Control:
	## The section was closed (the host frees itself after its fade).
	signal closed

	var panel: Control
	var scrim: ColorRect
	## The shown section's MenuCog target ("" when shown by panel alone): its close goes back to its SECTION_PARENT.
	var section_id := ""
	## The holder of the shown panel.
	var holder: Control
	var _closing := false

	func _init() -> void:
		name = "CogSection"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = UiLayers.CONFIRM_DIALOG
		scrim = ColorRect.new()
		scrim.name = "Scrim"
		scrim.color = Gilt.DIM_SCRIM
		scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(scrim)

	## Adds this host to `screen` and shows `p` (a MenuLeaf or a StatsDialog) in it.
	func show_panel(screen: Control, p: Control) -> void:
		screen.add_child(self)
		_mount(p)
		Sfx.play("panel_open")
		if not UIStyle.reduce_motion:
			scrim.modulate.a = 0.0
			scrim.create_tween().tween_property(scrim, "modulate:a", 1.0, UIStyle.dur(0.16))

	## Shows section `id` in place of the shown one (group N: Credits from Settings, and back), the dim kept: the old
	## panel fades out where it stood, the new one opens with the Gilt modal's fade and settle.
	func swap(id: String) -> void:
		if _closing:
			return
		var p := MenuCog.build_section(id, self)
		if p == null:
			return
		var old := holder
		section_id = id
		if old != null and is_instance_valid(old):
			old.name = "OldHolder"
			for c in old.find_children("*", "Control", true, false):
				(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			old.propagate_call("set_process_input", [false])
			old.propagate_call("set_process_unhandled_input", [false])
			if UIStyle.reduce_motion or not is_inside_tree():
				old.queue_free()
			else:
				var tw := old.create_tween()
				tw.tween_property(old, "modulate:a", 0.0, UIStyle.dur(0.12))
				tw.tween_callback(old.queue_free)
		_mount(p)
		Sfx.play("panel_open")

	## Esc, the x or Close: back to the section this one opened from (SECTION_PARENT), else closes.
	func step_back() -> void:
		if _closing:
			return
		if MenuCog.SECTION_PARENT.has(section_id):
			swap(String(MenuCog.SECTION_PARENT[section_id]))
		else:
			close()

	func _mount(p: Control) -> void:
		panel = p
		holder = Control.new()
		holder.name = "Holder"
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		if p.has_signal(&"close_requested"):
			p.connect(&"close_requested", step_back)
		if p is StatsDialog:
			(p as StatsDialog).show_in(holder)
		elif p is GiltModal:
			(p as GiltModal).open(holder)
		else:
			holder.add_child(p)

	## True once the section has started to close.
	func is_closing() -> bool:
		return _closing or is_queued_for_deletion()

	## Fades the section and its dim out, then frees them.
	func close() -> void:
		if _closing:
			return
		_closing = true
		Sfx.play("panel_close")
		closed.emit()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if UIStyle.reduce_motion or not is_inside_tree():
			queue_free()
			return
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.12))
		tw.tween_callback(queue_free)

	## Esc closes the section before the screen underneath sees it (the screens read Esc in _input).
	func _input(e: InputEvent) -> void:
		if _closing or not is_visible_in_tree():
			return
		if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo \
				and (e as InputEventKey).keycode == KEY_ESCAPE:
			if get_tree().root.find_child("TablePreview", true, false) != null:
				return   # the table preview closes first
			Sfx.play("back")
			get_viewport().set_input_as_handled()
			step_back()
