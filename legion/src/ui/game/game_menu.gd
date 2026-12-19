class_name GameMenu
extends RefCounted
## Top strip of the match screen (connection state, Chat and the burger Menu button beside the opponent's plate), the
## in-game menu (the series score, a campaign run's seed, Results once the series is over and its result closed,
## Settings, View lobby / Stop watching, Main menu and Quit,
## then the red group under a divider: whatever forfeits, Abandon campaign last), the interface
## settings popup and the confirmation dialogs for leaving, conceding or abandoning a campaign (`leave_plan`; the
## table of every situation is design/ui-feedback-2026-12-09-menus.md).
##
## Owner, 9 Dec 2026 (second pass): colour by consequence. Main menu and Quit are plain rows at the top when leaving
## loses nothing or saves (`leave_is_safe`), and join the red group only when leaving forfeits a duel or abandons a
## series or a campaign. Batch 4 (design review M10): the words of the main menu's and the campaign map's menus,
## "Main menu" and "Quit to desktop" (owner, 10 Dec 2026 b #49: "Main Menu, Quit to Desktop, and Concede Game or
## Abandon Campaign", the label the campaign map uses too, #32).
##
## Owner, 9 Dec 2026: the menu wears the look of the main menu's cog dropdown and the campaign map's menu
## (GiltDropdown: the dark grained panel, the gold notch under its button, Lucide icon + Cinzel rows lit by the
## gold wash). It stays one persistent popup (it grows out of its button, Esc toggles it, a click off it closes it).

const SETTINGS_W := 400.0
## Gilt field (owner 5 Dec 2026; field.png "Top Tools"): the Menu button is a 38 px square Gilt tool with the
## Lucide three-line menu (burger) icon (owner, 11 Dec 2026, #8: "The settings cog during a game should be replaced with
## a burger menu icon"; it was the cog since 9 Dec), the rules book (appendix) left of it, 8 px apart, ending just left
## of the sidebar.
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
## Owner, 9 Dec 2026, batch 4: the in-game Settings plate's insets (left/right, top/bottom) and the gap between its
## head, rule and form: GiltModal's (36, 28) and 18, so it is laid out as every regular modal.
const MODAL_PAD := Vector2(36, 28)
const MODAL_GAP := 18
## Veil behind the in-game settings and the appendix (design review #13: the standard modal scrim, GiltModal's;
## batch 4, design review M15: both in-game modals dim what is behind them the same).
const SETTINGS_VEIL := Gilt.DIM_SCRIM
## In-game menu opening (design review #14): it grows out of the Menu button corner.
const MENU_OPEN_SCALE := 0.94
const MENU_OPEN_DROP := 8.0
## The Menu button's icon (Lucide "menu", the burger of field.png's top tools, the series pages and the campaign map).
const MENU_ICON := "menu"
## The in-game menu's rows: [key, label, icon]. Their order on screen is `row_order` (it depends on the situation).
## Owner, 11 Dec 2026 (group M): "results" (Results, the trophy) opens the closed series result again; it leads the
## menu while the final board is being read.
const MENU_ITEMS := [["results", "Results", "trophy"], ["settings", "Settings", "settings"], ["spectators", "View lobby", "users"],
	["stop", "Stop watching", "eye-off"], ["return", "Main menu", "log-out"], ["concede", "Concede game", "flag"],
	["quit", "Quit to desktop", "x"], ["abandon", "Abandon campaign", "flag"]]
## Rows that are always red (each forfeits or ends something); Main menu and Quit are red only when
## leaving does (LEAVE_ITEMS, `leave_is_safe`).
const DANGER_ITEMS := ["concede", "abandon"]
const LEAVE_ITEMS := ["return", "quit"]
## Inset of the menu panel around its rows (GiltDropdown.PAD).
const MENU_PAD := GiltDropdown.PAD
## Gap between the Menu button strip and the popups under it.
const POPUP_GAP := 8.0

## The host screen this component works on.
var gs: GameScreen
## Strip along the top edge (menu button, connection state).
var top_strip: Control
## Connection state text.
var conn_label: Label
## The in-game menu popup (the GiltDropdown look).
var game_menu: GiltPanel
## The menu's column: the series section, the rows and the red group's divider.
var menu_body: VBoxContainer
## The gold diamond on the menu's top edge, under the button it hangs from.
var notch: GiltDiamond
## Campaign (owner, 9 Dec 2026): the run's seed as the menu's first line (the seed icon and the code, not a choice,
## as in the campaign map's cog menu); hidden elsewhere.
var seed_row: GiltDropdown.Row
## The divider above the red group (hidden when nothing is red).
var danger_divider: GiltRule
## The settings popup.
var settings_popup: PanelContainer
## The in-game menu's rows (GiltDropdown.Row) by key (MENU_ITEMS: settings, spectators, stop, return, concede,
## abandon, quit).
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
## Owner, 9 Dec 2026, batch 4: the settings plate's round close button (top right, GiltModal's).
var settings_close: GiltRoundButton
## Design review round 2 (m10): the centred Defaults button under the form (the main menu's Settings footer).
var settings_defaults: GiltButton
## L13: the full-window click catcher under the open in-game menu (a click on it closes the menu).
var outside_catcher: Control
var _dialog_root: ConfirmDialog
## L13: true while the in-game menu plays its closing motion; its tween.
var _closing: bool = false
var _close_tw: Tween
var _open_tw: Tween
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
	# M9 (owner, 9 Nov): an icon button, no "Menu" text (the tooltip names it); the burger (owner, 11 Dec 2026, #8).
	var menu_b := FieldButton.round_tool(MENU_ICON)   # #24 (owner, 11 Dec 2026): a round container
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


## The seed code of the campaign run this screen plays ("" outside a campaign).
static func run_seed(view: Dictionary) -> String:
	var c = view.get("campaign", {})
	return String((c as Dictionary).get("seed", "")) if c is Dictionary else ""


## Shows the run's seed as the menu's first line in a campaign room.
func _refresh_seed() -> void:
	if seed_row == null:
		return
	var code := run_seed(gs.view)
	seed_row.label = CampaignRun.pretty_code(code)
	seed_row.visible = code != ""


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
	# In-game menu (Menu button / Esc): the seed (campaign), Settings (View lobby, Stop watching), then the red group
	# under a divider. Owner, 9 Dec 2026: the cog dropdown's look (GiltDropdown); a row is red only when using it
	# forfeits or abandons something (row_order). Owner, 10 Dec 2026 (b): Main menu, Quit, then Concede game / Abandon.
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
	var panel := GiltPanel.new(Vector4(MENU_PAD, MENU_PAD, MENU_PAD, MENU_PAD), false)
	panel.name = "GameMenu"
	panel.fill = Gilt.MODAL_FILL       # the cog dropdown's panel (GiltDropdown._init)
	panel.grain = 0.16
	panel.shadow_blur = 22.0
	panel.shadow_dy = 10.0
	panel.shadow_color = Color(0, 0, 0, 0.7)
	panel.radius = 3.0
	game_menu = panel
	game_menu.visible = false
	game_menu.z_index = UiLayers.GAME_MENU
	gs.add_child(game_menu)
	menu_body = VBoxContainer.new()
	menu_body.name = "Rows"
	menu_body.add_theme_constant_override("separation", 2)
	panel.add_child(menu_body)
	notch = GiltDiamond.new(9.0)
	notch.name = "Notch"
	panel.add_child(notch, false, Node.INTERNAL_MODE_FRONT)   # outside the panel's layout
	_build_series(menu_body)
	seed_row = GiltDropdown.Row.new("", "seed", "shuffle", false)   # a line, not a choice (the map's cog menu)
	seed_row.name = "Menu_seed"
	seed_row.set_tip("Seed")   # owner, 10 Dec 2026
	seed_row.visible = false
	menu_body.add_child(seed_row)
	danger_divider = GiltRule.new(true, true, 7.0)
	danger_divider.name = "DangerDivider"
	menu_body.add_child(danger_divider)
	# A2: "View lobby" for online players, "Stop watching" instead of returning for a spectator; "Abandon campaign"
	# instead of "Concede game" in a campaign (refresh_items shows the right set for the current view, in order).
	var acts := {"results": func(): game_menu.visible = false; gs.overlays.open_results(),
		"settings": func(): game_menu.visible = false; _show_popup(settings_popup),
		"spectators": func(): game_menu.visible = false; gs.spectate.toggle_list(),
		"stop": func(): confirm_forfeit(false),
		"return": func(): confirm_forfeit(false),
		"concede": func(): game_menu.visible = false; _confirm_concede(),
		"abandon": func(): game_menu.visible = false; confirm_abandon_run(),
		"quit": func(): confirm_forfeit(true)}
	for it in MENU_ITEMS:
		var key := String(it[0])
		var row := GiltDropdown.Row.new(String(it[1]), key, String(it[2]))
		row.name = "Menu_" + key
		row.danger = key in DANGER_ITEMS
		row.pressed.connect(acts[key])
		menu_body.add_child(row)
		items[key] = row
	refresh_items()
	game_menu.visibility_changed.connect(func():
		outside_catcher.visible = game_menu.visible and not _closing
		hold_anchor(game_menu.visible and not _closing))
	# Settings (design review #12, #13): the shared SettingsForm (the same builder as the main menu's Settings) over
	# the standard veil. Owner, 9 Dec 2026, batch 4: centred in the window (layout_popups), no Close button at the
	# bottom; a click on the veil and Esc still close it. Design review round 2 (N1, m10): the main menu's Settings
	# exactly, wherever it opens: the title-only head (Cinzel title, round close button, divider; no kicker), the form at
	# its full width and the centred Defaults footer.
	settings_veil = ColorRect.new()
	settings_veil.name = "SettingsVeil"
	settings_veil.color = SETTINGS_VEIL
	settings_veil.visible = false
	settings_veil.z_index = UiLayers.GAME_MENU
	settings_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_veil.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: close_settings())
	gs.add_child(settings_veil)
	var set_plate := HousePanel.new("", "", Vector2(MODAL_PAD.x, MODAL_PAD.y), MODAL_GAP, false)
	set_plate.name = "SettingsPanel"
	settings_popup = set_plate
	settings_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	settings_popup.visible = false
	settings_popup.z_index = UiLayers.GAME_MENU
	gs.add_child(settings_popup)
	settings_popup.visibility_changed.connect(func(): settings_veil.visible = settings_popup.visible)
	var sv := set_plate.body
	var head := GameMenu.modal_head("", "Settings", close_settings)
	sv.add_child(head)
	settings_close = head.get_meta(&"close")
	var rule := GiltRule.new(true, true)
	rule.name = "HeadRule"
	sv.add_child(rule)
	settings_form = SettingsForm.new(func(_on): gs.fx.finish_all(); gs.render_all())
	settings_form.custom_minimum_size.x = SettingsForm.form_width()   # the main menu's Settings width
	sv.add_child(settings_form)
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_child(footer)
	settings_defaults = GiltButton.new("Defaults", "secondary", "rotate-ccw")   # as MenuCog.build_section's
	settings_defaults.name = "Defaults"
	settings_defaults.pressed.connect(settings_form.reset_defaults)
	footer.add_child(settings_defaults)


## Owner, 9 Dec 2026, batch 4: the head of a regular modal (GiltModal's, so the in-game Settings match every other
## modal): the Cinzel title at the left, under an optional gold italic eyebrow ("" for none: design review round 2,
## N1, the regular modals are title-only), the round close button at the right, its top level with the head's. `on_close` runs on a press. The button is the head's "close" meta.
static func modal_head(eyebrow: String, title: String, on_close: Callable) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.name = "Head"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(col)
	if eyebrow != "":
		var eb := Gilt.eyebrow(eyebrow.to_upper(), 13, Gilt.GOLD, 4.0)
		eb.name = "Eyebrow"
		col.add_child(eb)
	if title != "":
		var t := Gilt.heading(title, 30, Gilt.IVORY, 3.0)
		t.name = "Title"
		col.add_child(t)
	var close := GiltChips.round_button("x")
	close.name = "Close"
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.set_meta(Sfx.BUTTON_META, "back")   # as the main menu's panels' close button (MenuLeaf)
	close.pressed.connect(on_close)
	head.add_child(close)
	head.set_meta(&"close", close)
	return head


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
## corner), kept on screen; its notch sits under the button's centre (GiltDropdown).
func _place_menu() -> void:
	game_menu.reset_size()
	var mw := game_menu.get_combined_minimum_size().x
	var a := anchor_override
	var centre_x := menu_anchor_right() - MENU_BUTTON.x / 2.0
	if a != null and is_instance_valid(a) and a.is_visible_in_tree():
		var r := a.get_global_rect()
		var inv := gs.get_global_transform().affine_inverse()
		var right := (inv * Vector2(r.end.x, 0)).x
		var top := (inv * Vector2(0, r.end.y)).y + POPUP_GAP
		var ax := clampf(right - mw, float(UIStyle.SAFE_HUD), gs.size.x - mw - float(UIStyle.SAFE_HUD))
		game_menu.position = Vector2(roundf(ax), roundf(top))
		centre_x = (inv * r.get_center()).x
	else:
		var x := maxf(float(UIStyle.SAFE_HUD), menu_anchor_right() - mw)
		game_menu.position = Vector2(roundf(x), popup_top())
	var nx := clampf(centre_x - game_menu.position.x, 14.0, maxf(14.0, mw - 14.0))
	notch.position = (Vector2(nx, 0.0) - notch.size / 2.0).round()


## Places the settings popup and the menu (called after the banner and pause are placed). Owner, 9 Dec 2026, batch
## 4: the settings plate is centred in the window, as every modal over a full-window veil (it was centred over the
## board left of the sidebar, half the sidebar's width left of the middle, and further off over the draft's page).
func layout_popups(w: float) -> void:
	settings_popup.reset_size()
	var ss := settings_popup.get_combined_minimum_size()
	var sz := Vector2(maxf(SETTINGS_W, ss.x), ss.y)
	var h := gs.size.y
	settings_popup.size = sz
	settings_popup.position = centred(Vector2(w, h), sz)
	settings_veil.position = Vector2.ZERO
	settings_veil.size = Vector2(w, h)
	if not (game_menu.visible or _closing):
		_place_menu()


## Top-left of a `size` plate centred in a `room` window (whole px; never above or left of the window).
static func centred(room: Vector2, size: Vector2) -> Vector2:
	return ((room - size) / 2.0).floor().max(Vector2.ZERO)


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


## Shows the in-game menu rows that fit this screen, in `row_order`: a spectator gets Settings, Stop watching and
## Quit; everyone online also gets View lobby (J22, with the spectator count). Concede game shows only while a game is
## being played (between duels there is nothing to concede; the host would refuse it), never in the tutorial (it
## refuses it) nor in a campaign, where Abandon campaign takes its place at every stage, always the last row.
## Main menu and Quit are red, below the divider, only when leaving forfeits (`leave_is_safe`).
func refresh_items() -> void:
	_refresh_seed()
	if items.is_empty():
		return
	var spec := gs.is_spectator()
	var camp := is_campaign(gs.view)
	var n: int = gs.spectate.watchers().size()
	item("spectators").visible = gs.is_network()
	item("spectators").label = "View lobby (%d watching)" % n if n > 0 else "View lobby"
	item("concede").visible = (not spec and not camp and not is_tutorial(gs.view)
			and String(gs.view.get("stage", "")) == "game" and not gs.mv.is_empty() and int(gs.mv.get("winner", -1)) == -1)
	item("abandon").visible = camp and not spec
	item("return").visible = not spec
	item("stop").visible = spec
	# Group M (owner, 11 Dec 2026): after the series, with its result closed over the final board, Results opens it
	# again. Main menu and Quit are plain then (leave_is_safe: nothing is forfeited), and there is nothing to concede.
	item("results").visible = gs.overlays != null and gs.overlays.results_closed \
		and String(gs.view.get("stage", "")) == Series.STAGE_OVER
	var safe := leave_is_safe(gs.view, spec)
	for k in LEAVE_ITEMS:
		item(k).danger = not safe
	var order := row_order(safe)
	var at := series_box.get_index() + 1
	for node in [seed_row] + (order[0] as Array).map(func(k): return item(k)) + [danger_divider] \
			+ (order[1] as Array).map(func(k): return item(k)):
		if (node as Node).get_index() != at:
			menu_body.move_child(node, at)
		at += 1
	danger_divider.visible = (order[1] as Array).any(func(k): return item(k).visible)
	# One width for every row: the widest label (View lobby with its count, the seed), at least the dropdown's.
	var w := GiltDropdown.WIDTH - 2.0 * MENU_PAD
	for r in [seed_row] + items.values():
		w = maxf(w, (r as GiltDropdown.Row).content_width())
	for r in [seed_row] + items.values():
		(r as GiltDropdown.Row).custom_minimum_size.x = w


## The menu's rows top to bottom as [plain keys, red keys] (owner, 9 Dec 2026: colour by consequence). `safe` (see
## `leave_is_safe`): Main menu and Quit sit with Settings; otherwise they lead the red group. Owner, 10 Dec 2026 (b,
## #49): Main menu, Quit, then Concede game or Abandon campaign, always in that order (Quit was between Main menu
## and Concede game's J13 place). Abandon campaign is always last.
static func row_order(safe: bool) -> Array:
	var top := ["results", "settings", "spectators", "stop"]
	if safe:
		return [top + LEAVE_ITEMS, ["concede", "abandon"]]
	return [top, ["return", "quit", "concede", "abandon"]]


## True when Main menu / Quit lose nothing here: they leave at once or offer a save (leave_plan has
## no choice, or one that keeps the series or the run). False when every way out forfeits or abandons.
static func leave_is_safe(view: Dictionary, spectator: bool = false) -> bool:
	var plan := leave_plan(view, false, spectator)
	if plan.is_empty():
		return true
	for c in plan["choices"]:
		if String(c[1]) in SAFE_ACTIONS:
			return true
	return false


## The menu row `key` (MENU_ITEMS).
func item(key: String) -> GiltDropdown.Row:
	return items[key] as GiltDropdown.Row


## True when `view` is a campaign room (the run's opening draft, a fight or a rest).
static func is_campaign(view: Dictionary) -> bool:
	return String(view.get("mode", "")) == "campaign" or view.has("campaign")


## True in the guided tutorial.
static func is_tutorial(view: Dictionary) -> bool:
	return view.has("tutorial") or String(view.get("mode", "")) == "tutorial"


## Final review (2026-11-05): closes the in-game Settings popup with the panel_close cue and the
## closing motion, as the in-game menu (L13) and the other popovers; false when it was not open.
## The round close button at the top right (owner, 9 Dec 2026, batch 4), a click on the veil and Esc all come here.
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


## Keyboard / gamepad in the open menu (as GiltDropdown): Up / Down move the focus over the shown rows, an Accept key
## (`accept`, KeyBinds) presses the focused one. Returns true when key `k` was used.
func nav_key(k: int, accept: bool = false) -> bool:
	if not game_menu.visible or _closing:
		return false
	var shown: Array = menu_body.get_children().filter(func(c):
		return c is GiltDropdown.Row and (c as GiltDropdown.Row).visible and (c as GiltDropdown.Row).active)
	if shown.is_empty():
		return false
	var at := shown.find(gs.get_viewport().gui_get_focus_owner())
	if k == KEY_UP or k == KEY_DOWN:
		var step := 1 if k == KEY_DOWN else -1
		var nxt := 0 if at == -1 and step == 1 else posmod(at + step, shown.size())
		(shown[nxt] as Control).grab_focus()
		return true
	if accept and at != -1:
		(shown[at] as BaseButton).pressed.emit()
		return true
	return false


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
	_kill_open()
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


## Ends the opening motion (the menu is closing or shown again).
func _kill_open() -> void:
	if _open_tw != null and _open_tw.is_valid():
		_open_tw.kill()
	_open_tw = null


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


## Shows a popover with its opening animation. The in-game menu grows out of the Menu button (review #14:
## from its top-right corner, 8 px of drop, panel_in; it fades in as the cog dropdown, with the panel_open cue);
## the settings pop in the middle of the window.
func _show_popup(p: Control) -> void:
	p.visible = true
	p.reset_size()
	if p == game_menu:
		_kill_open()
		for k in items:
			item(k).reset()
		_place_menu()
		Sfx.play("panel_open")
		_grow_from_button()
		return
	layout_popups(gs.size.x)
	(p as HousePanel).appear()


## The in-game menu's open motion: scale 0.94 -> 1 pivoting on its top-right corner (under the
## Menu button) while it drops 8 px into place; a plain fade under reduce motion (appear's).
func _grow_from_button() -> void:
	game_menu.modulate.a = 1.0
	game_menu.scale = Vector2.ONE
	if UIStyle.reduce_motion or not game_menu.is_inside_tree():
		return
	var rest := game_menu.position
	game_menu.pivot_offset = Vector2(game_menu.size.x, 0)
	game_menu.scale = Vector2.ONE * MENU_OPEN_SCALE
	game_menu.position = rest - Vector2(0, MENU_OPEN_DROP)
	game_menu.modulate.a = 0.0
	var tw := game_menu.create_tween().set_parallel(true)
	_open_tw = tw
	tw.tween_property(game_menu, "modulate:a", 1.0, UIStyle.dur(0.12))   # GiltDropdown.open_at's fade
	UIStyle.tween_token(tw, game_menu, "scale", Vector2.ONE, "panel_in")
	UIStyle.tween_token(tw, game_menu, "position", rest, "panel_in")
	tw.chain().tween_callback(func(): game_menu.pivot_offset = game_menu.size / 2.0)


## Main menu / Quit (and the window's close button): what leaving does here, as a dialog
## (owner, 9 Dec 2026: every situation reviewed; the table is design/ui-feedback-2026-12-09-menus.md). Returns {}
## when the screen is left at once (nothing is lost: a spectator, the tutorial, a finished series, a host that is
## gone), else {"title", "text", "tag", "choices": [[label, action, style], ...]}, the cancel last. Actions:
## "suspend" (save the series and leave), "forfeit" (forfeit the series and leave), "leave" (leave, nothing sent),
## "save_room" (a campaign room's rewards end as they stand, the run takes the room and is saved, then leave),
## "abandon_run" (delete the campaign run's save and leave), "" (close the dialog). Styles: "danger" for a forfeit
## or anything that loses progress, "primary" for a save, "" for Keep playing.
##   - A duel: leaving forfeits the series (the game in a single game). No save point mid-duel.
##   - The deck choice or draft: no game played yet, leaving abandons the series.
##   - Between duels (rewards, who goes first): Save (resumable from Saved Series; online the host keeps the save)
##     or Forfeit.
##   - Campaign (owner, 9 Dec 2026): leaving a duel forfeits it, and so the run (its save is deleted, as Abandon
##     campaign): no retrying a fight from the map. The opening draft is saved before it starts (the run resumes
##     there, same offers). A won fight's rewards and a rest end with what was bought: the room counts as done,
##     the gold left is kept and the run is saved on the map after it.
static func leave_plan(view: Dictionary, quit: bool, spectator: bool = false) -> Dictionary:
	var verb := "quit" if quit else "leave"
	var stage := String(view.get("stage", ""))
	var net: Dictionary = view.get("net", {})
	if spectator or is_tutorial(view) or stage in ["", Series.STAGE_OVER] or bool(net.get("host_gone", false)):
		return {}
	var keep := ["Keep playing", "", ""]
	if is_campaign(view):
		if stage == Series.STAGE_GAME:
			return {"title": ABANDON_RUN_TITLE, "text": "", "tag": "Campaign",
				"choices": [["Abandon and %s" % verb, "abandon_run", "danger"], keep]}
		var kind := String((view.get("campaign", {}) as Dictionary).get("kind", ""))
		var draft := kind == "draft" or stage == Series.STAGE_DECKS
		return {"title": QUIT_TITLE if quit else MAIN_MENU_TITLE, "text": DRAFT_RESTARTS if draft else "",
			"tag": "Campaign", "choices": [["Save and %s" % verb, "leave" if draft else "save_room", "primary"], keep]}
	var what := "series" if int(view.get("best_of", 1)) > 1 else "game"
	if stage == Series.STAGE_DECKS:   # no game played yet (deck choice / draft)
		return {"title": "Abandon the %s?" % what, "text": "", "tag": "Leave game",
			"choices": [["Abandon and %s" % verb, "forfeit", "danger"], keep]}
	if bool(view.get("at_checkpoint", false)):
		# Owner (8 Dec 2026): between duels the dialog is its title and buttons, no explanation.
		return {"title": "Leave the series?", "text": "", "tag": "Leave game",
			"choices": [["Save and %s" % verb, "suspend", "primary"], ["Forfeit and %s" % verb, "forfeit", "danger"], keep]}
	# Owner (7 Dec 2026): mid-duel the dialog is just the question; the title names what is forfeited.
	return {"title": "Forfeit the %s?" % what, "text": "", "tag": "Leave game",
		"choices": [["Forfeit and %s" % verb, "forfeit", "danger"], keep]}


## Titles of a campaign stage's save-and-leave dialog (batch 4, design review M10: the menu's words, Main menu and
## Quit).
const MAIN_MENU_TITLE := "Leave for the main menu?"
const QUIT_TITLE := "Quit the game?"
## Title of every dialog that ends a campaign run (as the map's Abandon campaign; owner, 9 Dec 2026).
const ABANDON_RUN_TITLE := "Abandon campaign?"
## The one line of the opening draft's leave dialog: the run is saved before the draft, so the picks made are not
## kept (its seed gives the same offers again).
const DRAFT_RESTARTS := "The draft starts over."
## leave_plan actions that keep the series or the run (leave_is_safe).
const SAFE_ACTIONS := ["suspend", "leave", "save_room"]


## Asks before leaving (leave_plan), then leaves the way the choice says.
func confirm_forfeit(quit: bool) -> void:
	game_menu.visible = false
	var plan := leave_plan(gs.view, quit, gs.is_spectator())
	if plan.is_empty():
		# Nothing to keep or forfeit (a spectator, the tutorial, a finished series...): leaving goes at once, but quitting
		# still asks (owner, 11 Dec 2026: "you should always ask to quit").
		if quit:
			_choices("Quit to desktop?", "", [ConfirmDialog.choice("Quit", func(): _leave(true, ""), "danger"),
				ConfirmDialog.choice("Cancel")], "Quit")
		else:
			_leave(quit, "")
		return
	var list := []
	for c in plan["choices"]:
		list.append(ConfirmDialog.choice(String(c[0]), _action(String(c[1]), quit), String(c[2])))
	_choices(String(plan["title"]), String(plan["text"]), list, String(plan["tag"]))


## The callable of leave_plan action `act` (an empty Callable closes the dialog).
func _action(act: String, quit: bool) -> Callable:
	if act == "suspend":
		return func(): _save_and_leave(quit)
	if act == "forfeit":
		return func(): _leave(quit, "forfeit_series")
	if act == "leave":
		return func(): _leave(quit, "")
	if act == "abandon_run":
		return func(): _abandon_run(quit)
	if act == "save_room":
		return func(): _leave(quit, "leave_room")
	return Callable()


## Campaign: Abandon campaign asks first (red), then ends the run: its save is deleted (as the map's Abandon) and
## the game goes back to the main menu.
func confirm_abandon_run() -> void:
	game_menu.visible = false
	_choices(ABANDON_RUN_TITLE, "", [ConfirmDialog.choice("Abandon", func(): _abandon_run(false), "danger"),
		ConfirmDialog.choice("Keep playing")], "Campaign")


## Deletes the campaign run's save (CampaignRun.delete_save, the map's abandon path) and leaves.
func _abandon_run(quit: bool) -> void:
	RunHistory.record_campaign(CampaignRun.load_saved(), "abandoned")   # the game history (owner, 10 Dec 2026 b, #13)
	CampaignRun.delete_save()
	_leave(quit, "")


## Save and quit / leave. Online the other player can start the next duel while this dialog is
## open; a series is only saved between duels, so if that happened the choice is asked again
## (now forfeit-only) instead of leaving without a save.
func _save_and_leave(quit: bool) -> void:
	if bool(gs.view.get("at_checkpoint", false)):
		_leave(quit, "suspend")
	else:
		confirm_forfeit(quit)


## #7 (18 Dec 2026): the pause panel's Save and leave (the opponent saved and left: the series waits under Resume).
func save_and_leave() -> void:
	_save_and_leave(false)


## #7: the pause panel's Main menu once the host is gone: leaves at once, nothing is sent.
func leave_now() -> void:
	_leave(false, "")


## Leaves the screen after sending `cmd` ("suspend": saved, "forfeit_series", "leave_room": a campaign room's
## rewards end and the run is saved with the room done (main.gd _watch_room, at once), or "" for nothing).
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


## Concede game: the title asks, nothing more (owner, 10 Dec 2026, b #50: no "The series goes on." line; the
## scoreboard already shows where the series stands).
func _confirm_concede() -> void:
	_dialog("Concede this game?", "", "Concede", func(): gs.send({"t": "concede"}), "Concede", "danger")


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
