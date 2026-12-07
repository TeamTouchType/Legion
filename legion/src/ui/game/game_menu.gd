class_name GameMenu
extends RefCounted
## Top strip of the match screen (connection state, Chat and the icon Menu button beside the
## opponent's plate), the in-game menu (the series score, Settings, Return to menu, Concede game, Quit
## to desktop), the interface settings popup and the confirmation dialogs for leaving or conceding.

const SETTINGS_W := 400.0
## Gilt field (owner 5 Dec 2026; field.png "Top Tools"): the Menu button is a 38 px square Gilt tool with the
## Lucide menu icon, the rules book (appendix) left of it, 8 px apart, ending just left of the sidebar.
const MENU_BUTTON := Vector2(FieldGeo.TOOL, FieldGeo.TOOL)
## P batch B6 (owner, 18 Nov): Chat beside it is an icon button of the same size (was a 96 px text button).
const CHAT_BUTTON := MENU_BUTTON
const PLATE_GAP := 12.0
## Gap between the top tools' right edge and the sidebar (field.png: 1246 to 1268).
const SIDEBAR_GAP := FieldGeo.SIDE_X - (FieldGeo.TOOLS_X + 2.0 * FieldGeo.TOOL + FieldGeo.TOOL_GAP)
## M4 (owner, 9 Nov): the series score sits at the top of the in-game menu. The scoreboard plaque
## scales down to fit SERIES_W (px) and fits each name into SERIES_NAME_MAX (px at full size).
const SERIES_W := 340.0
const SERIES_NAME_MAX := 124.0
## Veil behind the in-game settings (design review #13: the standard modal veil).
const SETTINGS_VEIL := Color(0, 0, 0, 0.55)
## In-game menu opening (design review #14): it grows out of the Menu button corner.
const MENU_OPEN_SCALE := 0.94
const MENU_OPEN_DROP := 8.0
## In-game menu items that end the game (Danger family, design review #14).
const DANGER_ITEMS := ["concede", "quit"]
## Gap between the Menu button strip and the popups under it.
const POPUP_GAP := 8.0

## The host screen this component works on.
var gs: GameScreen
## Strip along the top edge (menu button, connection state).
var top_strip: Control
## Connection state text.
var conn_label: Label
## The in-game menu popup.
var game_menu: PanelContainer
## The settings popup.
var settings_popup: PanelContainer
## The in-game menu's buttons by key (settings, spectators, concede, return, stop, quit).
var items: Dictionary = {}
## The icon Menu button in the top strip (left of the opponent's plate).
var menu_button: Button
## L26 / M4: the series scoreboard, at the top of the in-game menu (hidden in a single game).
var scoreboard: SeriesScoreboard
## M4: the menu's series section (the scoreboard, a status line and a divider); shown with the
## scoreboard.
var series_box: VBoxContainer
## M4: the series status line under the scoreboard ("Ana wins the series"; hidden while it is played).
var series_status: Label
var _sb_holder: Control
## The top strip's button row (its right end follows the opponent's plate).
var _row: HBoxContainer
## The veil behind the in-game settings (shown with it).
var settings_veil: ColorRect
## The shared settings form inside the settings popup.
var settings_form: SettingsForm
## L13: the full-window click catcher under the open in-game menu (a click on it closes the menu).
var outside_catcher: Control
var _dialog_root: ConfirmDialog
## L13: true while the in-game menu plays its closing motion; its tween.
var _closing: bool = false
var _close_tw: Tween
var _menu_rest: Vector2
## P16 (owner, 6 Dec 2026): a button the menu opens under instead of the field's Menu button (the series
## pages' settings cog). Used only while it is visible.
var anchor_override: Control = null


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the top strip: connection label and the Menu button.
func build_top_strip() -> void:
	top_strip = Control.new()
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_strip.z_index = UiLayers.TOP_STRIP     # UI review F12: the Menu button is never under a burst
	gs.add_child(top_strip)
	var row := HBoxContainer.new()
	row.name = "TopRow"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UIStyle.sp("md")
	row.offset_right = -UIStyle.sp("lg")   # layout() ends it at the opponent's plate
	# M9: level with the top of the opponent's plate.
	row.offset_top = FieldGeo.TOOLS_Y
	row.offset_bottom = FieldGeo.TOOLS_Y + MENU_BUTTON.y - GameScreen.TOP_H
	row.add_theme_constant_override("separation", int(FieldGeo.TOOL_GAP))
	top_strip.add_child(row)
	_row = row
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	conn_label = Gilt.eyebrow("", 14, Gilt.BAD, 1.0)
	conn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(conn_label)
	# M9 (owner, 9 Nov): an icon button, no "Menu" text (the tooltip names it).
	var menu_b := FieldButton.tool("menu")
	menu_b.name = "MenuButton"
	menu_b.custom_minimum_size = MENU_BUTTON
	menu_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_b.tooltip_text = "Menu"
	menu_b.pressed.connect(toggle)
	row.add_child(menu_b)
	menu_button = menu_b
	# A1 / A2: Chat sits right before Menu; the spectator badge (and Watch button) before Chat.
	gs.chat.build(row, menu_b)
	if gs.chat.button != null:
		gs.chat.button.custom_minimum_size = CHAT_BUTTON   # review #15: the strip's button size, 12 px apart
		gs.chat.button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gs.appendix.build(row, menu_b)   # B6: the appendix icon between Chat and Menu
	gs.spectate.build(row, gs.chat.button)


## J15 (owner, 22 Oct): while the series modal is up the top strip (Menu, Chat, spectator badge) draws
## above its full-window dim, where it is; `false` returns it to its in-game layer.
func raise_top_strip(on: bool) -> void:
	if top_strip != null:
		top_strip.z_index = UiLayers.SERIES_TOP_STRIP if on else UiLayers.TOP_STRIP


## True when global point `at` is over one of the top strip's visible buttons (Menu, Chat, Watch...).
func over_top_button(at: Vector2) -> bool:
	if top_strip == null or not top_strip.is_visible_in_tree():
		return false
	for b in top_strip.find_children("*", "BaseButton", true, false):
		if (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().has_point(at):
			return true
	return false


## Builds the in-game menu and the settings popup (hidden).
func build_popups() -> void:
	# In-game menu (Menu button / Esc): Settings, Return to menu, then the destructive group.
	# Design review #14: 16 px inset, 12 px between items, a divider before the destructive group,
	# which uses the Danger family (Concede game, Quit to desktop). J13 (owner, 22 Oct): Concede game
	# comes below Return to menu.
	# L13 (owner, 5 Nov): a click anywhere off the open menu closes it (with its close cue and
	# motion). A transparent catcher under the menu takes that click, so it never reaches the board.
	# M1 (owner, 9 Nov): GUI input picks controls by tree order, not z_index, so the catcher must come
	# BEFORE the menu among the screen's children (added after it, it swallowed every click on the menu).
	# O30 (owner, 7 Dec 2026): while the menu is open its button (the field's Menu button, or a series page's
	# cog) stays lit, and the catcher shows the pointing hand over the top-right buttons; a click there still
	# lands on the catcher, which closes the menu (as GiltDropdown does for the main menu's cog).
	var catcher := OutsideCatcher.new()
	catcher.passes = pass_through_buttons
	outside_catcher = catcher
	outside_catcher.name = "MenuOutsideCatcher"
	outside_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	outside_catcher.z_index = UiLayers.GAME_MENU - 1
	outside_catcher.visible = false
	outside_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outside_catcher.gui_input.connect(_on_outside_input)
	gs.add_child(outside_catcher)
	var menu_plate := HousePanel.new("Menu", "", Vector2(UIStyle.sp("lg"), UIStyle.sp("lg")), UIStyle.sp("md"))
	game_menu = menu_plate
	game_menu.visible = false
	game_menu.z_index = UiLayers.GAME_MENU
	gs.add_child(game_menu)
	var gmv := menu_plate.body
	_build_series(gmv)
	# A2: "Spectators" for online players, "Stop watching" instead of conceding / returning for a
	# spectator (refresh_items shows the right set for the current view).
	for it in [["settings", "Settings", func(): game_menu.visible = false; _show_popup(settings_popup)],
			["spectators", "Spectators", func(): game_menu.visible = false; gs.spectate.toggle_list()],
			["return", "Return to menu", func(): confirm_forfeit(false)],
			["stop", "Stop watching", func(): confirm_forfeit(false)],
			["concede", "Concede game", func(): game_menu.visible = false; _confirm_concede()],
			["quit", "Quit to desktop", func(): confirm_forfeit(true)]]:
		var key := String(it[0])
		if key == "concede":
			var rule := GiltRule.new(true, true, 7.0)
			rule.name = "DestructiveDivider"
			gmv.add_child(rule)
		var gb := FieldButton.danger(it[1], 13) if key in DANGER_ITEMS else FieldButton.secondary(it[1], 13)
		gb.name = "Menu_" + key
		gb.custom_minimum_size = Vector2(240, 42)
		gb.pressed.connect(it[2])
		gmv.add_child(gb)
		items[it[0]] = gb
	refresh_items()
	game_menu.visibility_changed.connect(func():
		outside_catcher.visible = game_menu.visible and not _closing
		hold_anchor(game_menu.visible and not _closing))
	# Settings (design review #12, #13): the shared SettingsForm (the same builder as the main
	# menu's Settings), centred on the board over the standard veil, with a 44 px Close.
	settings_veil = ColorRect.new()
	settings_veil.name = "SettingsVeil"
	settings_veil.color = Gilt.DIM_SCRIM
	settings_veil.visible = false
	settings_veil.z_index = UiLayers.GAME_MENU
	settings_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_veil.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: close_settings())
	gs.add_child(settings_veil)
	var set_plate := HousePanel.new("In game", "", Vector2(36, 28), 18)
	settings_popup = set_plate
	settings_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	settings_popup.visible = false
	settings_popup.z_index = UiLayers.GAME_MENU
	gs.add_child(settings_popup)
	settings_popup.visibility_changed.connect(func(): settings_veil.visible = settings_popup.visible)
	var sv := set_plate.body
	set_plate.add_headline("Settings", 30, false, 10.0, false)
	settings_form = SettingsForm.new(func(_on): gs.fx.finish_all(); gs.render_all())
	sv.add_child(settings_form)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var cl := FieldButton.secondary("Close", 14)
	cl.name = "Close"
	cl.custom_minimum_size = Vector2(180, 44)
	cl.pressed.connect(close_settings)
	row.add_child(cl)
	sv.add_child(row)


## M4: the series section at the top of the in-game menu: the scoreboard plaque (scaled to fit), a
## status line and a divider before the menu items. Hidden with the scoreboard (a single game, the
## tutorial): GameSidebar.update_scoreboard keeps the scoreboard current.
func _build_series(parent: Control) -> void:
	series_box = VBoxContainer.new()
	series_box.name = "MenuSeries"
	series_box.visible = false
	series_box.add_theme_constant_override("separation", UIStyle.sp("sm"))
	parent.add_child(series_box)
	_sb_holder = Control.new()
	_sb_holder.name = "ScoreboardHolder"
	_sb_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	series_box.add_child(_sb_holder)
	scoreboard = SeriesScoreboard.new()
	scoreboard.compact = true   # M batch (owner, 10 Nov): only the middle section, names in seat colours
	scoreboard.name_max = SERIES_NAME_MAX
	_sb_holder.add_child(scoreboard)
	scoreboard.laid_out.connect(_fit_scoreboard)
	scoreboard.visibility_changed.connect(func(): series_box.visible = scoreboard.visible)
	series_status = Gilt.eyebrow("", 13, Gilt.MUTED, 1.0)
	series_status.name = "SeriesStatus"
	series_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	series_box.add_child(series_status)
	var rule := GiltRule.new(true, true, 7.0)
	rule.name = "SeriesDivider"
	series_box.add_child(rule)


## M4: scales the scoreboard to the menu's series width and refreshes the status line.
func _fit_scoreboard() -> void:
	var sb := scoreboard
	var k := minf(1.0, SERIES_W / maxf(1.0, sb.size.x))
	sb.scale = Vector2(k, k)
	_sb_holder.custom_minimum_size = (sb.size * k).ceil()
	sb.place()
	series_status.text = series_status_text(sb.m)
	series_status.visible = series_status.text != ""


## M4: the line under the menu's scoreboard once the series is decided ("Ana wins the series"); ""
## while it is being played (N batch, owner 16 Nov: no "Game 2 · first to 2 wins" line).
static func series_status_text(md: Dictionary) -> String:
	if md.is_empty() or not bool(md["over"]):
		return ""
	var w := int(md["winner"])
	return "%s wins the series" % String(md["names"][w]) if w in [0, 1] else "Series over"


## Places the top strip over the play field and the popups under it, against the sidebar. M9: the
## button row ends PLATE_GAP left of the opponent's plate, so the Menu button sits beside it.
func layout(w: float) -> void:
	top_strip.position = Vector2.ZERO
	top_strip.size = Vector2(w - gs.sidebar_w, GameScreen.TOP_H)
	_row.offset_right = -(top_strip.size.x - menu_anchor_right())


## x (screen-local) of the Menu button's right edge: SIDEBAR_GAP left of the sidebar (field.png).
func menu_anchor_right() -> float:
	return gs.size.x - gs.sidebar_w - SIDEBAR_GAP


## M9: the top edge of a popover opened from the top-right button row (menu, chat, lobby list): just
## under the buttons, which sit level with the opponent's plate.
static func popup_top() -> float:
	return FieldGeo.TOOLS_Y + MENU_BUTTON.y + POPUP_GAP


## M9: places the in-game menu under the Menu button, right edges aligned (it grows out of that
## corner), kept on screen.
func _place_menu() -> void:
	game_menu.reset_size()
	var mw := game_menu.get_combined_minimum_size().x
	var a := anchor_override
	if a != null and is_instance_valid(a) and a.is_visible_in_tree():
		var r := a.get_global_rect()
		var inv := gs.get_global_transform().affine_inverse()
		var right := (inv * Vector2(r.end.x, 0)).x
		var top := (inv * Vector2(0, r.end.y)).y + POPUP_GAP
		var ax := clampf(right - mw, float(UIStyle.SAFE_HUD), gs.size.x - mw - float(UIStyle.SAFE_HUD))
		game_menu.position = Vector2(roundf(ax), roundf(top))
		return
	var x := maxf(float(UIStyle.SAFE_HUD), menu_anchor_right() - mw)
	game_menu.position = Vector2(roundf(x), popup_top())


## Places the settings popup and the menu (called after the banner and pause are placed).
func layout_popups(w: float) -> void:
	settings_popup.reset_size()
	var ss := settings_popup.get_combined_minimum_size()
	var sw := maxf(SETTINGS_W, ss.x)
	var board_w := w - gs.sidebar_w
	var h := gs.size.y
	settings_popup.size = Vector2(sw, ss.y)
	settings_popup.position = Vector2(floorf((board_w - sw) / 2.0), maxf(GameScreen.TOP_H, floorf((h - ss.y) / 2.0)))
	settings_veil.position = Vector2.ZERO
	settings_veil.size = Vector2(w, h)
	if not (game_menu.visible or _closing):
		_place_menu()


## Connection state in the top strip (network games only). A1 (owner feedback 20 Oct): a healthy
## connection shows nothing (no "Connected (steam)"); only a pause or a missing opponent is named.
func update_conn() -> void:
	var net: Dictionary = gs.view.get("net", {})
	if net.is_empty():
		conn_label.text = ""
	elif String(gs.view.get("stage", "")) == "over":
		conn_label.text = ""   # P batch (owner, 18 Nov): after the series a leaving opponent is no news
	elif net.get("paused", false):
		conn_label.text = "● Paused"
	elif not net.get("opponent_connected", true) and not gs.is_spectator():
		conn_label.text = "● Opponent not connected"
	else:
		conn_label.text = ""
	conn_label.visible = conn_label.text != ""
	conn_label.add_theme_color_override("font_color", UIStyle.BAD)
	refresh_items()


## Shows the in-game menu buttons that fit this screen: a spectator gets Settings, Stop watching and
## Quit; everyone online also gets View lobby (J22, with the spectator count). Concede game shows only while a game
## is being played (between duels there is nothing to concede; the host would refuse it).
func refresh_items() -> void:
	if items.is_empty():
		return
	var spec := gs.is_spectator()
	var n: int = gs.spectate.watchers().size()
	(items["spectators"] as Button).visible = gs.is_network()
	(items["spectators"] as Button).text = "View lobby (%d watching)" % n if n > 0 else "View lobby"
	(items["concede"] as Button).visible = (not spec and String(gs.view.get("stage", "")) == "game"
			and not gs.mv.is_empty() and int(gs.mv.get("winner", -1)) == -1)
	(items["return"] as Button).visible = not spec
	(items["stop"] as Button).visible = spec


## Final review (2026-11-05): closes the in-game Settings popup with the panel_close cue and the
## closing motion, as the in-game menu (L13) and the other popovers; false when it was not open.
## The Close button, a click on the veil and Esc all come here.
func close_settings() -> bool:
	var hp := settings_popup as HousePanel
	if not hp.is_open():
		return false
	hp.dismiss()
	return true


## Hides every top-strip popover (menu, settings, chat, spectators) before another opens.
func close_popups() -> void:
	game_menu.visible = false
	settings_popup.visible = false
	if gs.chat.panel != null:
		gs.chat.panel.visible = false
	if gs.spectate.panel != null:
		gs.spectate.panel.visible = false
	if gs.appendix.panel != null:
		gs.appendix.panel.visible = false


## Opens or closes the in-game menu (closes the settings popup).
func toggle() -> void:
	Sfx.play("select")
	settings_popup.visible = false
	if gs.chat.panel != null:
		gs.chat.panel.visible = false
	if gs.spectate.panel != null:
		gs.spectate.panel.visible = false
	if gs.appendix.panel != null:
		gs.appendix.panel.visible = false
	if game_menu.visible and not _closing:
		close_menu()
	else:
		_stop_closing()
		refresh_items()
		_show_popup(game_menu)
		outside_catcher.visible = true   # L13 (a menu reopened mid-close never stopped being visible)
		hold_anchor(true)                # O30 (likewise: no visibility change to light it)
		gs.hover.clear()


## L13: closes the in-game menu with the panel_close cue and the reverse of its opening motion (it
## shrinks back into the Menu button corner, rising 8 px as it fades; a plain hide under reduce
## motion). Returns false when the menu was not open.
func close_menu() -> bool:
	if not game_menu.visible or _closing:
		return false
	Sfx.play("panel_close")
	if UIStyle.reduce_motion or not game_menu.is_inside_tree():
		game_menu.visible = false
		return true
	_closing = true
	outside_catcher.visible = false
	hold_anchor(false)
	game_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE   # no clicks on a closing menu
	var rest := game_menu.position
	_menu_rest = rest
	game_menu.pivot_offset = Vector2(game_menu.size.x, 0)
	_close_tw = game_menu.create_tween().set_parallel(true)
	UIStyle.tween_token(_close_tw, game_menu, "modulate:a", 0.0, "panel_out")
	UIStyle.tween_token(_close_tw, game_menu, "scale", Vector2.ONE * MENU_OPEN_SCALE, "panel_out")
	UIStyle.tween_token(_close_tw, game_menu, "position", rest - Vector2(0, MENU_OPEN_DROP), "panel_out")
	_close_tw.chain().tween_callback(func():
		_stop_closing()
		game_menu.visible = false)
	return true


## L13: ends a closing motion at once and leaves the menu at rest (still visible).
func _stop_closing() -> void:
	if _close_tw != null and _close_tw.is_valid():
		_close_tw.kill()
	_close_tw = null
	if _closing:
		_closing = false
		game_menu.modulate.a = 1.0
		game_menu.scale = Vector2.ONE
		game_menu.position = _menu_rest
		game_menu.pivot_offset = game_menu.size / 2.0
		game_menu.mouse_filter = Control.MOUSE_FILTER_STOP


## O30: the top-right buttons over which the open menu's catcher shows the pointing hand: the top strip's
## visible buttons and, while a series page anchors the menu, the buttons beside its cog (the cog, chat,
## spectators).
func pass_through_buttons() -> Array:
	var out: Array = []
	if top_strip != null and is_instance_valid(top_strip) and top_strip.is_visible_in_tree():
		out.append_array(top_strip.find_children("*", "BaseButton", true, false))
	var a := anchor_override
	if a != null and is_instance_valid(a) and a.is_visible_in_tree():
		out.append(a)
		var row := a.get_parent()
		if row != null:
			out.append_array(row.find_children("*", "BaseButton", true, false))
	return out


## O30: the button the menu hangs from now: a visible series page cog, else the field's Menu button.
func anchor_button() -> Control:
	var a := anchor_override
	if a != null and is_instance_valid(a) and a.is_visible_in_tree():
		return a
	return menu_button


var _held: Control = null


## O30: lights the menu's button while the menu is open (`on`) and releases it when it closes.
func hold_anchor(on: bool) -> void:
	if _held != null and is_instance_valid(_held) and (not on or _held != anchor_button()):
		GameMenu.hold_lit(_held, false)
		_held = null
	if on:
		_held = anchor_button()
		if _held != null:
			GameMenu.hold_lit(_held, true)


## O30: shows button `b` in its hover look whatever the pointer does (`on`), or returns it to normal: a
## GiltIconButton (the cog, the page chat tool) through its `held`; a Gilt tool Button (Menu, Chat) by
## wearing its hover stylebox and icon colour.
static func hold_lit(b: Control, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	if "held" in b:
		b.set("held", on)
		return
	var btn := b as Button
	if btn == null:
		return
	if on:
		if btn.has_meta(&"o30_held"):
			return
		btn.set_meta(&"o30_held", [btn.get_theme_stylebox("normal"), btn.get_theme_color("icon_normal_color")])
		btn.add_theme_stylebox_override("normal", btn.get_theme_stylebox("hover"))
		btn.add_theme_color_override("icon_normal_color", btn.get_theme_color("icon_hover_color"))
	elif btn.has_meta(&"o30_held"):
		var keep: Array = btn.get_meta(&"o30_held")
		btn.remove_meta(&"o30_held")
		btn.add_theme_stylebox_override("normal", keep[0])
		btn.add_theme_color_override("icon_normal_color", keep[1])


## O30: true while button `b` is held lit by its open popup.
static func is_held(b: Control) -> bool:
	if b == null:
		return false
	if "held" in b:
		return bool(b.get("held"))
	return b.has_meta(&"o30_held")


## O30: the open menu's full-window click catcher: it takes every click (a click anywhere, the Menu button
## included, closes the menu) and shows the pointing hand over the buttons `passes` returns.
class OutsideCatcher extends Control:
	## Returns the Controls over which the hand cursor shows (an Array of Control).
	var passes: Callable = func() -> Array: return []

	## The cursor at local point `p`: the pointing hand over one of the buttons, else the arrow.
	func cursor_at(p: Vector2) -> Control.CursorShape:
		var g := get_global_transform() * p
		for b in passes.call():
			var c := b as Control
			if c != null and is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(g):
				return Control.CURSOR_POINTING_HAND
		return Control.CURSOR_ARROW

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			mouse_default_cursor_shape = cursor_at((e as InputEventMouseMotion).position)


## L13: a press anywhere off the open menu closes it (and goes no further).
func _on_outside_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		outside_catcher.accept_event()
		close_menu()


## Shows a house popover with its opening animation. The in-game menu grows out of the Menu
## button (review #14: from its top-right corner, 8 px of drop, panel_in with the panel_open cue);
## the settings pop in the middle of the board with their title's sweep.
func _show_popup(p: Control) -> void:
	p.visible = true
	p.reset_size()
	if p == settings_popup:
		layout_popups(gs.size.x)
	elif p == game_menu:
		_place_menu()
	var hp := p as HousePanel
	hp.appear()
	if p == game_menu:
		_grow_from_button()
	var tt: TitleText = p.get_meta(&"headline") if p.has_meta(&"headline") else null
	if tt != null:
		tt.play_sweep()


## The in-game menu's open motion: scale 0.94 -> 1 pivoting on its top-right corner (under the
## Menu button) while it drops 8 px into place; a plain fade under reduce motion (appear's).
func _grow_from_button() -> void:
	if UIStyle.reduce_motion or not game_menu.is_inside_tree():
		return
	var rest := game_menu.position
	game_menu.pivot_offset = Vector2(game_menu.size.x, 0)
	game_menu.scale = Vector2.ONE * MENU_OPEN_SCALE
	game_menu.position = rest - Vector2(0, MENU_OPEN_DROP)
	var tw := game_menu.create_tween().set_parallel(true)
	UIStyle.tween_token(tw, game_menu, "scale", Vector2.ONE, "panel_in")
	UIStyle.tween_token(tw, game_menu, "position", rest, "panel_in")
	tw.chain().tween_callback(func(): game_menu.pivot_offset = game_menu.size / 2.0)


## Return to menu / Quit to desktop (and the window's close button). G01: between duels (rewards,
## who goes first) the series is saved, so the dialog offers Save and quit / Forfeit and quit /
## Keep playing ("leave" instead of "quit" for Return to menu). During a duel there is no save
## point, so leaving forfeits; during the deck choice nothing has been played, so it abandons.
## The mid-duel leave dialog's title, its only text (owner, 7 Dec 2026).
const FORFEIT_TITLE := "Are you sure?"


func confirm_forfeit(quit: bool) -> void:
	game_menu.visible = false
	var verb := "quit" if quit else "leave"
	var net: Dictionary = gs.view.get("net", {})
	if gs.is_spectator():
		_leave(quit, "")     # A2: a spectator leaves freely; nothing is sent, nothing forfeited
		return
	if not gs.has_live_series() or net.get("host_gone", false):
		_leave(quit, "")     # nothing to keep or forfeit (or the host is gone: nobody to tell)
		return
	var stage := String(gs.view.get("stage", ""))
	if stage == "decks":   # no game played yet (deck choice / draft)
		_choices("Abandon game?", "Are you sure you want to abandon your game?", [
			ConfirmDialog.choice("Abandon and %s" % verb, func(): _leave(quit, "forfeit_series"), "danger"),
			ConfirmDialog.choice("Keep playing")])
	elif bool(gs.view.get("at_checkpoint", false)):
		_choices("Leave the series?", save_text(), [
			ConfirmDialog.choice("Save and %s" % verb, func(): _save_and_leave(quit), "primary"),
			ConfirmDialog.choice("Forfeit and %s" % verb, func(): _leave(quit, "forfeit_series"), "danger"),
			ConfirmDialog.choice("Keep playing")])
	else:
		# Owner (7 Dec 2026): mid-duel the dialog is just the question; the buttons say what leaving does.
		_choices(FORFEIT_TITLE, "", [
			ConfirmDialog.choice("Forfeit and %s" % verb, func(): _leave(quit, "forfeit_series"), "danger"),
			ConfirmDialog.choice("Keep playing")])


## The Save and quit explanation for this kind of series (G01).
func save_text() -> String:
	var tail := " Forfeiting ends the series now as a loss."
	if not gs.is_network():
		return "The series is saved here, so you can resume it later from Resume on the main menu." + tail
	if gs.view.get("net", {}).get("is_host", false):
		return "The series is saved on this computer. Resume it later from Resume on the main menu, and your opponent can join again to continue." + tail
	return "The series is saved on the host's computer. When %s resumes it, join their game again to continue." % String(gs.view["names"][0]) + tail


## Save and quit / leave. Online the other player can start the next duel while this dialog is
## open; a series is only saved between duels, so if that happened the choice is asked again
## (now forfeit-only) instead of leaving without a save.
func _save_and_leave(quit: bool) -> void:
	if bool(gs.view.get("at_checkpoint", false)):
		_leave(quit, "suspend")
	else:
		confirm_forfeit(quit)


## Leaves the screen after sending `cmd` ("suspend": saved, "forfeit_series", or "" for nothing).
func _leave(quit: bool, cmd: String) -> void:
	if cmd != "":
		gs.send({"t": cmd})
	if quit or gs.is_network():
		# A couple of frames so a network command is flushed before the connection closes.
		var tree := gs.get_tree()
		await tree.process_frame
		await tree.process_frame
		if not is_instance_valid(gs):
			# The screen closed meanwhile (for example a dropped connection took it down).
			if quit:
				tree.quit()
			return
	if quit:
		gs.get_tree().quit()
	else:
		gs.leave_to_menu.emit()


## Opens the shared dialog with `list` choices (one at a time).
func _choices(title: String, text: String, list: Array, tag: String = "Leave game") -> void:
	close_dialog()
	_dialog_root = ConfirmDialog.open_choices(gs, title, text, list, tag)
	gs.hover.clear()


## The open confirmation dialog, or null.
func dialog() -> ConfirmDialog:
	if _dialog_root != null and is_instance_valid(_dialog_root) and not _dialog_root.is_queued_for_deletion():
		return _dialog_root
	return null


## Opens the shared confirmation dialog over the screen (one at a time). `style` is the confirm's
## button family ("danger" for a step that cannot be undone: Keep playing then holds the focus).
func _dialog(title: String, text: String, confirm: String, on_yes: Callable, tag: String = "Leave game", style: String = "primary") -> void:
	close_dialog()
	_dialog_root = ConfirmDialog.open(gs, title, text, confirm, on_yes, "Keep playing", tag, style)
	gs.hover.clear()


## Closes the open confirmation dialog; returns true when there was one.
func close_dialog() -> bool:
	if _dialog_root != null and is_instance_valid(_dialog_root) and not _dialog_root.is_queued_for_deletion():
		_dialog_root.close()
		_dialog_root = null
		return true
	_dialog_root = null
	return false


func _confirm_concede() -> void:
	_dialog("Concede this game?", "Your opponent wins this game; the series continues.", "Concede", func(): gs.send({"t": "concede"}), "Concede", "danger")


## M9 (owner, 9 Nov): the Menu button's icon: three rounded gold bars in the house style, with a soft
## dark under-stroke; brighter while the button is hovered. Click-through.
class MenuGlyph extends Control:
	## Bar length and thickness, and the step between bars, as shares of the glyph's size.
	const BAR_W := 0.46
	const BAR_H := 0.072
	const BAR_STEP := 0.17

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var b := get_parent() as BaseButton
		var lit := b != null and b.is_hovered()
		var col := UIStyle.GOLD_HI if lit else UIStyle.GOLD
		var s := minf(size.x, size.y)
		var c := size / 2.0
		var half := s * BAR_W / 2.0
		var th := maxf(2.0, s * BAR_H)
		for i in 3:
			var y := c.y + (float(i) - 1.0) * s * BAR_STEP
			draw_line(Vector2(c.x - half, y + 1.0), Vector2(c.x + half, y + 1.0), Color(0, 0, 0, 0.55), th + 1.0, true)
			draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), col, th, true)
			draw_circle(Vector2(c.x - half, y), th / 2.0, col, true, -1.0, true)
			draw_circle(Vector2(c.x + half, y), th / 2.0, col, true, -1.0, true)


## Music and sound-effect volume sliders with mute boxes (game settings and main menu).
static func audio_controls(fs: int) -> Control:
	Sfx.load_settings()
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	for row in [["Music volume", Music.get_volume(), Music.is_muted(), Music.set_volume, Music.set_muted],
			["Sound effects", Sfx.get_volume(), Sfx.is_muted(), Sfx.set_volume, Sfx.set_muted]]:
		g.add_child(UIStyle.label(row[0], fs, UIStyle.TEXT))
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = row[1]
		sl.custom_minimum_size = Vector2(170, 24)
		sl.value_changed.connect(row[3])
		sl.value_changed.connect(func(_v: float): Sfx.slider_tick())   # L1: a bead click per step
		if row[0] == "Sound effects":
			sl.drag_ended.connect(func(_c): Sfx.play("select"))
		g.add_child(sl)
		var mb := CheckBox.new()
		mb.text = "Mute"
		mb.button_pressed = row[2]
		mb.toggled.connect(row[4])
		g.add_child(mb)
	return g
