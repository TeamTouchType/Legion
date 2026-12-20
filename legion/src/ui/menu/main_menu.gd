class_name MainMenu
extends Control
## The main menu: two kinds of view over the menu painting, and the dialogs and sections that open over them.
##
## - The top level: the top bar (the player's profile at the left; the gem count and the menu button at the right), the
##   LEGION title block, the items (ROOT_ITEMS; Continue only while a game is saved), the identity foot and, at the right,
##   three fanned cards (MenuCardFan) over the box of the most recently played saved game (MenuSeriesPanel).
## - A page (PAGES, MenuPage): a row of banners that open further pages, or a panel of its own class: BotPanel, LobbyPanel,
##   CampaignPanel, the lessons, Join Game's FriendsPanel.
##
## The menu button opens the same small menu on either (MenuCog's rows); its sections, the profile's panels and Saved games
## open centred over the dimmed view. A click on the profile opens the chooser (ProfileMenu).
##
## The menu edits the shared SessionOptions; everything that leaves it is a signal handled by Main. Esc (Main forwards it to
## step_back) closes what is open over the view, else goes up one page.

## Emitted when a game against the bot is chosen.
signal bot_requested
## Campaign: a new run from seed code `code` ("" = a random seed).
signal campaign_new_requested(code: String)
## Campaign: resume the saved run.
signal campaign_resume_requested
## Emitted when the Host Game screen's LAN switch changes.
signal host_lan_toggled(on: bool)
## Emitted to join a game found on the local network (Join Game).
signal lan_join_requested(host: String, port: int)
## Emitted to start the lobby's series (Start series; enabled once a guest has joined and is ready).
signal steam_host_requested
## Emitted to open Steam's invite dialog for the open lobby (the open seat). The player stays on the Host Game page.
signal steam_invite_requested
## Emitted when the Host Game screen opens as the host: Main opens the lobby at once, so others can join from their
## Join Game screen.
signal lobby_opened
## Emitted when the Host Game screen is left (close, crumb, Esc, another page) as `role` "host" or
## "guest": Main leaves the lobby.
signal lobby_closed(role: String)
## Emitted when the guest presses Ready up (`on` true) or Unready (false).
signal lobby_ready_toggled(on: bool)
## Emitted to resume a saved series.
signal resume_requested(id: String, mode: String)
## Emitted to open the Decks page (the Collection item).
signal decks_requested
## Emitted to start the guided tutorial at lesson `lesson`.
signal tutorial_requested(lesson: int)
## Emitted when the series length or deck mode changes.
signal series_options_changed
## Emitted to open the game history page (the profile chooser's History).
signal history_requested
## Emitted when the gem count at the top right is clicked: the gem shop.
signal gem_shop_requested

## The top level's items [label, target]. "resume" is Continue, shown only while a game can be continued; its label names
## the game while there is one ("Continue series"), and is "Continue" (opening Saved games) while there are several.
const ROOT_ITEMS := [["Continue", "resume"], ["Play", "@play"], ["Collection", "decks"], ["Settings", "settings"],
	["Quit", "quit"]]
## The rows of the menu button's menu: every menu screen's (MenuCog).
const COG_ITEMS := MenuCog.MENU_ITEMS
## The panels shown centred over the dimmed view: the menu's, the profile chooser's and the saved games.
const CENTRED_SECTIONS := ["settings", "credits", "customisation", "stats", "saves"]
## The pages: name -> [title, the page the crumb returns to ("" = the top level)].
const PAGES := {
	"play": ["Play", ""], "online": ["Multiplayer", "play"], "host": ["Host Game", "online"],
	"join": ["Join Game", "online"], "bot": ["Versus Bot", "solo"], "tutorial": ["Tutorial", "play"],
	"solo": ["Single player", "play"], "campaign": ["Campaign", "solo"],
}
## Top-level item offered first to a profile that has not played yet; opens lesson 1.
const PLAY_TUTORIAL_ITEM := ["Tutorial", "play_tutorial"]

## Layout of the top level (main-menu.png, 1600 x 1000).
const TITLE_POS := Vector2(120, 186)
const LOGO_PX := 112
const TAGLINE_PX := 21
## The rule under the tagline spans the wordmark.
const RULE_W := 0.0
const MENU_POS := Vector2(120, 400)
const MENU_W := 440.0
const MENU_GAP := 6
const ITEM_PX := 30
const FOOT_POS := Vector2(120, 948)
const STATUS_POS := Vector2(120, 918)
## The profile block's tooltip.
const PROFILE_TIP := "Profile"
const PAGE_STATUS_POS := Vector2(56, 900)
const SERIES_POS := Vector2(850, 740)

## The banners of the pages (play.png, online.png): the card whose art each shows (drawn from the top of the art), its
## icon, eyebrow, title, the line under the image and its tint.
const BANNERS := {
	"tutorial": {"eyebrow": "Learn", "title": "Tutorial", "art": 215, "icon": "graduation-cap", "tint": Color("7bd08f"),
		"desc": "Learn the game"},
	"solo": {"eyebrow": "Solo", "title": "Single player", "art": 38, "icon": "user", "tint": Color("e8c25a"),
		"desc": "Play the bot"},
	"bot": {"eyebrow": "Practice", "title": "Versus Bot", "art": 146, "icon": "bot", "tint": Color("e8c25a"),
		"desc": "Sharpen your skills"},
	"campaign": {"eyebrow": "Adventure", "title": "Campaign", "art": 37, "icon": "scroll", "tint": Color("c98a4e"),
		"desc": "Begin the adventure"},
	"online": {"eyebrow": "Online", "title": "Multiplayer", "art": 218, "icon": "globe", "tint": Color("5aa8e6"),
		"desc": "Play your friends"},
	"host": {"eyebrow": "Create a lobby", "title": "Host Game", "art": 29, "icon": "flag", "tint": Color("e8c25a"),
		"desc": "Setup a series"},
	"join": {"eyebrow": "Find a lobby", "title": "Join Game", "art": 73, "icon": "users", "tint": Color("7bd08f"),
		"desc": "Join a friends lobby"},
}
## The card whose art each banner shows, by name (a test pins BANNERS' ids to them).
const BANNER_CARDS := {
	"tutorial": "Fledgling Cosmic Dragon", "solo": "The Lone Warrior", "online": "Kingpin of the Marked Claw",
	"bot": "Akiramari", "campaign": "Solomon, the Captain", "join": "Man's Best Friend", "host": "The Sweeper",
}
## Play page banners: left edge, top, gap (play.png); Online page: the wider banners (online.png).
const PLAY_BANNERS_POS := Vector2(310, 199)
const PLAY_BANNER_GAP := 28
const ONLINE_BANNERS_POS := Vector2(422, 196)
const ONLINE_BANNER_GAP := 40
const ONLINE_BANNER_W := 358.0
const ONLINE_ART := Vector2(274, 274)

## Asked before a new series replaces the saved one of its kind (one series and one multiplayer series are kept).
const REPLACE_TITLE := "Replace saved series?"
## The question before the saved campaign is abandoned.
const ABANDON_TITLE := "Abandon campaign?"
## Saved games' question before a saved series is dropped, and the word of the confirms.
const ABANDON_SERIES_TITLE := "Abandon series?"
const ABANDON_WORD := "Abandon"
## View cross-fade and the per-item stagger of a view's items.
const FADE_TIME := 0.2
const STAGGER := 0.035

## The menu backdrop (static, J2: never animates its transform). Its child 0 is the painting.
var backdrop: Control
## Notices from Main (a failed Steam action, an unreadable save), at the foot of either view.
var status_label: Label
var top_bar: GiltTopBar
## The cog of the top bar and its dropdown while open (else null).
var cog: MenuCog
var cog_menu: GiltDropdown
var card_fan: MenuCardFan
var series_panel: MenuSeriesPanel
## The Continue item (null while nothing is saved).
var continue_button: MenuItem
## The shown page ("" = the top level) and its view (null at the top level).
var page := ""
var page_view: MenuPage
## The banners of the shown Play / Online page by name ("tutorial", "bot", "online", "host", "join").
var banners := {}
## Whose lobby the Host Game page shows: "host" (this player's) or "guest" (a friend's).
var lobby_role := "host"
## Set while a page is built for the series result's Try again: Versus Bot and the lobby keep the deck or draft choice
## instead of opening with none, so the player is back with the same setup.
var keep_choices := false
## The Host Game page's panel (null on every other page).
var lobby: LobbyPanel
## The saved multiplayer series (a SeriesStore.list() entry) the Host Game page resumes, else {}.
var lobby_resume: Dictionary = {}

var _options: SessionOptions
var _menu_leaf: String = ""
## The top level's items (MenuItems).
var _menu_list: VBoxContainer
## Holds the shown top-level content panel (a MenuLeaf) or nothing.
var _menu_center: Control
var _root_view: Control
var _page_holder: Control
var _showcase: Control
## Dims the top level behind a cog section (and its fade).
var _scrim: ColorRect
## Best of and the deck mode of the shown Versus Bot or lobby panel.
var rows: SeriesRows
## The open dialog over the menu (the profile chooser, the profile, the campaign's Options), else null.
var _dialog: GiltModal
## The seed code of the next new campaign run, set in its Options dialog ("" = random).
var campaign_seed := ""
## The shown campaign panel.
var _campaign_leaf: CampaignPanel
## The open "Abandon campaign?" (or "Abandon series?") confirmation, else null.
var _abandon_confirm: ConfirmDialog


func _init(options: SessionOptions) -> void:
	_options = options
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.install_button_sounds()
	_build()


func _ready() -> void:
	# Friends see the player in Legion's menus.
	SteamBridge.set_presence("online")


func _build() -> void:
	backdrop = _full("Backdrop")
	backdrop.add_child(GiltBackdrop.new("menu"))
	add_child(backdrop)
	_root_view = _full("RootView")
	add_child(_root_view)
	_showcase = _full("Showcase")
	_root_view.add_child(_showcase)
	_root_view.resized.connect(_seat_showcase)
	_seat_showcase()
	top_bar = _top_bar()
	_root_view.add_child(top_bar)
	var title := GiltLogo.block(LOGO_PX, TAGLINE_PX, RULE_W, 14.0, 10)
	MenuIdentity.seat_logo(title, LOGO_PX)
	title.name = "TitleBlock"
	title.position = TITLE_POS
	title.size = Vector2(520, 0)
	_root_view.add_child(title)
	_menu_list = VBoxContainer.new()
	_menu_list.name = "Menu"
	_menu_list.position = MENU_POS
	_menu_list.custom_minimum_size = Vector2(MENU_W, 0)
	_menu_list.add_theme_constant_override("separation", MENU_GAP)
	_root_view.add_child(_menu_list)
	var foot := MenuIdentity.foot()
	var last := (foot.get_child(foot.get_child_count() - 1) as Control).get_combined_minimum_size().y
	foot.position = FOOT_POS - Vector2(0, foot.get_combined_minimum_size().y - last)
	_root_view.add_child(foot)
	_root_view.add_child(MenuIdentity.version_label(FOOT_POS.y))
	_page_holder = _full("Pages")
	add_child(_page_holder)
	_scrim = ColorRect.new()
	_scrim.name = "Scrim"
	_scrim.color = Gilt.DIM_SCRIM
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.visible = false
	add_child(_scrim)
	_menu_center = _full("Center")
	add_child(_menu_center)
	status_label = Gilt.eyebrow("", 14, Gilt.BAD.lerp(Gilt.PARCH, 0.25), 0.5)
	status_label.name = "Status"
	status_label.position = STATUS_POS
	status_label.size = Vector2(460, 20)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(status_label)
	_build_root()
	_show_view(_root_view, false)


## In a window wider than the design the card fan and the saved game move over by half the extra width, between the menu
## and the right edge.
func _seat_showcase() -> void:
	var dx := roundf(maxf(0.0, _root_view.size.x - MenuPage.FRAME_W) / 2.0)
	_showcase.offset_left = dx
	_showcase.offset_right = dx


static func _full(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The top bar: the player's profile at the left; the gem count and the menu button at the right, as on every menu screen's
## bar. The menu button's choices open through this menu.
func _top_bar() -> GiltTopBar:
	var tb := GiltTopBar.new("", "", true)
	tb.back_button.visible = false
	MainMenu.shop_link(tb.right_box, gem_shop_requested.emit)
	cog = tb.cog
	cog.handler = func(): toggle_cog_menu(cog)
	tb.left_box.add_child(_profile_button())
	return tb


## Makes the gem count under `holder` (GiltTopBar.GemCount "Gems") run `fn` on a click: the main menu opens the gem shop as
## a screen of its own (other bars open it over themselves).
static func shop_link(holder: Node, fn: Callable) -> void:
	var g := holder.find_child("Gems", true, false) as GiltTopBar.GemCount
	if g == null:
		return
	g.clickable = true
	g.handler = fn


## The top bar's profile block as a button: hovered or focused, the name and the avatar's ring light in pale gold; a click
## (or Enter) opens the profile chooser.
func _profile_button() -> HBoxContainer:
	var prof := MenuIdentity.profile_block()
	prof.mouse_filter = Control.MOUSE_FILTER_STOP
	prof.focus_mode = Control.FOCUS_ALL
	prof.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	prof.tooltip_text = PROFILE_TIP
	var nm := prof.find_child("PlayerName", true, false) as Label
	var av := prof.get_node("Avatar") as GiltAvatar
	var light := func(on: bool) -> void:
		nm.add_theme_color_override("font_color", Gilt.GOLD_L if on else Gilt.IVORY)
		av.ring = Gilt.GOLD_L if on else Gilt.GOLD
		av.queue_redraw()
	prof.mouse_entered.connect(light.bind(true))
	prof.mouse_exited.connect(func(): light.call(prof.has_focus()))
	prof.focus_entered.connect(light.bind(true))
	prof.focus_exited.connect(light.bind(false))
	prof.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if (mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed) or e.is_action_pressed("ui_accept"):
			prof.accept_event()
			Sfx.play("click_primary")
			open_profile_menu())
	return prof


## Opens the profile chooser over the dimmed menu. A row closes it and opens its panel (profile_choice); Esc or the scrim
## close it.
func open_profile_menu() -> ProfileMenu:
	var m := ProfileMenu.new()
	m.chosen.connect(profile_choice)
	_open_dialog(m)
	return m


## The profile chooser's row `id`: "profile" opens the profile dialog; "history" asks Main for the game history page;
## "customisation" and "stats" show their panels centred over the dimmed menu (as the cog's sections are). Closing any
## of them returns to the menu.
func profile_choice(id: String) -> void:
	if dialog_open():
		_dialog.close()
	if id == "profile":
		open_profile()
	elif id == "history":
		history_requested.emit()
	elif id in CENTRED_SECTIONS:
		pick(id)


## Opens the profile dialog (the player's name and icon) over the dimmed menu.
func open_profile() -> ProfileDialog:
	var d := ProfileDialog.new()
	d.saved.connect(refresh_profile)
	_open_dialog(d)
	return d


## Rebuilds the top bar's profile block (after the profile dialog saved a new name or icon).
func refresh_profile() -> void:
	var old := top_bar.left_box.get_node_or_null("Profile")
	var at := old.get_index() if old != null else -1
	if old != null:
		top_bar.left_box.remove_child(old)
		old.queue_free()
	var prof := _profile_button()
	top_bar.left_box.add_child(prof)
	if at >= 0:
		top_bar.left_box.move_child(prof, at)


## Opens dialog `d` over the whole menu (closing one already open); Esc and step_back close it.
func _open_dialog(d: GiltModal) -> void:
	_close_cog()
	if dialog_open():
		_dialog.close()
	_dialog = d
	d.open(self)
	Sfx.play("panel_open")


## True while a dialog (the profile chooser, the profile, the campaign's Options) is open over the menu.
func dialog_open() -> bool:
	return _dialog != null and is_instance_valid(_dialog) and not _dialog.is_closing()


# ---------------------------------------------------------------- the top level

## The top level: the items (Continue while a series or a run is saved), the showcase and the series panel.
func _build_root() -> void:
	_free_children(_menu_list)
	_free_children(_showcase)
	var games := SavedGames.entries()
	continue_button = null
	series_panel = null
	for it in root_items(games):
		var target := String(it[1])
		var mi := MenuItem.new(String(it[0]), ITEM_PX, false)
		mi.custom_minimum_size.x = MENU_W
		mi.pressed.connect(func(): pick(target))
		_menu_list.add_child(mi)
		if target == "resume":
			continue_button = mi
	card_fan = MenuCardFan.new(MenuCardFan.showcase_ids())
	card_fan.paused_when = modal_open
	_showcase.add_child(card_fan)
	if not games.is_empty():
		# The most recently played game, the others stacked behind it; a click lists them all.
		series_panel = MenuSeriesPanel.new(games[0], games.size())
		series_panel.position = SERIES_POS
		series_panel.pressed.connect(func(): pick("saves"))
		_showcase.add_child(series_panel)
	_showcase.visible = showcase_shown()


## The top level's items for `games` (SavedGames.entries()): ROOT_ITEMS, Tutorial first for a profile that has not played.
func root_items(games: Array) -> Array:
	var items: Array = []
	for it in ROOT_ITEMS:
		if it[1] == "resume":
			if games.is_empty():
				continue
			items.append([SavedGames.continue_label(games), "resume"])
			continue
		items.append(it)
	if not PlayerProgress.has_played():
		items.insert(0, PLAY_TUTORIAL_ITEM)
	return items


## The top level's MenuItems in order (Continue included while shown).
func menu_items() -> Array[MenuItem]:
	var out: Array[MenuItem] = []
	for c in _menu_list.get_children():
		if c is MenuItem:
			out.append(c)
	return out


func _show_view(v: Control, animate: bool) -> void:
	if not animate or UIStyle.reduce_motion or not is_inside_tree():
		v.modulate.a = 1.0
		return
	v.modulate.a = 0.0
	create_tween().tween_property(v, "modulate:a", 1.0, FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func _free_children(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------- the menu button's menu

## Opens the cog's dropdown under `from` (the top bar's cog, or a page's; the top bar's when null), or
## closes it when open. The cog it hangs from stays lit while it is open.
func toggle_cog_menu(from: Control = null) -> void:
	if cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open():
		cog_menu.close()
		return
	var anchor: Control = from if from != null else (page_view.cog if page_view != null else cog)
	cog_menu = GiltDropdown.new(cog_items())
	cog_menu.name = "CogMenu"
	MenuCog.widen(cog_menu)
	cog_menu.chosen.connect(pick)
	var r := anchor.get_global_rect() if anchor.is_inside_tree() else Rect2(1520, 22, 28, 28)
	cog_menu.open_at(self, r, anchor)


## The cog's rows here: COG_ITEMS on a page; on the front page without Main menu (the player is already there).
func cog_items() -> Array:
	if page != "":
		return COG_ITEMS
	return COG_ITEMS.filter(func(it): return String(it[1]) != String(MenuCog.MAIN_MENU_ITEM[1]))


## True while the cog's dropdown is open.
func cog_menu_open() -> bool:
	return cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open()


# ---------------------------------------------------------------- navigation

## Chooses menu target `target`: "@<page>" opens a page, "resume" continues the one game that can be continued (several
## open Saved games), "decks", "quit", "main_menu" and "play_tutorial" act, any other target shows its panel over the view.
func pick(target: String) -> void:
	_close_cog()
	if target.begins_with("@"):
		open_page(target.substr(1))
		return
	match target:
		"quit":
			# It asks first, as every quit does (Main.quit_to_desktop).
			var scene := get_tree().current_scene
			if scene != null and scene.has_method("quit_to_desktop"):
				scene.call("quit_to_desktop")
			else:
				get_tree().quit()
		"main_menu":
			if page != "":
				open_page("")
		"decks":
			decks_requested.emit()
		"play_tutorial":
			tutorial_requested.emit(0)
		"resume":
			var games := SavedGames.entries()
			if games.size() == 1:
				var g: Dictionary = games[0]
				resume_game(String(g.get("id", "")), String(g.get("mode", SavedSeriesList.CAMPAIGN_MODE)))
			elif games.size() > 1:
				pick("saves")
		_:
			var panel := _leaf_panel(target)
			if panel == null:
				return
			# A section opens over the page it was chosen on (the page, and an open lobby, stay).
			if page != "" and not is_cog_section(target):
				_leave_page()
			_menu_leaf = target
			_mark_active()
			_set_center(panel)


## Continues saved game `id` played in mode `mode`: the campaign run (mode SavedSeriesList.CAMPAIGN_MODE), a
## multiplayer series this player hosts (its lobby, open_resume_lobby) or any other series (Main reopens it the way
## it was played: resume_requested).
func resume_game(id: String, mode: String) -> void:
	if mode == SavedSeriesList.CAMPAIGN_MODE:
		campaign_resume_requested.emit()
	elif mode in SeriesStore.ONLINE_MODES:
		open_resume_lobby(id)
	else:
		resume_requested.emit(id, mode)


## Abandons saved game `id` (mode `mode`) from Saved games, after asking: a series "Abandon series?", the campaign
## run "Abandon campaign?" (its gems so far are still paid).
func delete_game(id: String, mode: String) -> void:
	if mode == SavedSeriesList.CAMPAIGN_MODE:
		confirm_abandon_campaign()
	else:
		confirm_abandon_series(id)


## Asks before saved series `id` is dropped (abandon_series).
func confirm_abandon_series(id: String) -> ConfirmDialog:
	return _ask_abandon(ABANDON_SERIES_TITLE, "Series", abandon_series.bind(id))


## Asks before the saved campaign run is dropped (abandon_campaign).
func confirm_abandon_campaign() -> ConfirmDialog:
	return _ask_abandon(ABANDON_TITLE, "Campaign", abandon_campaign)


## The question `title` (the cancel holds the focus); Abandon runs `fn`.
func _ask_abandon(title: String, tag: String, fn: Callable) -> ConfirmDialog:
	if _abandon_confirm != null and is_instance_valid(_abandon_confirm):
		_abandon_confirm.close(false)
	_abandon_confirm = ConfirmDialog.open(self, title, "", ABANDON_WORD, fn, "Cancel", tag, "danger")
	return _abandon_confirm


## Abandons saved series `id`: deletes its save, rebuilds the top level (Continue follows the saves) and keeps Saved games
## open without it (closed when nothing is left), as abandoning the campaign run there does.
func abandon_series(id: String) -> void:
	SeriesStore.delete(id)
	_build_root()
	_refresh_saves()


## Saved games, when it is open, without a game just abandoned; closed when nothing is left.
func _refresh_saves() -> void:
	if _menu_leaf != "saves":
		return
	if SavedGames.entries().is_empty():
		step_back()
	else:
		_set_center(_leaf_panel("saves"))


## Resumes the multiplayer series saved as `id`: opens its lobby (the Host Game page as the host, LobbyPanel's resume
## look). Main opens the session with the saved series (lobby_opened, lobby_resume_id); once the saved opponent has joined
## and is ready, Resume series carries on.
func open_resume_lobby(id: String) -> void:
	var sv := {}
	for s in SeriesStore.list():
		if String(s["id"]) == id:
			sv = (s as Dictionary).duplicate()
	if sv.is_empty():
		status_label.text = "That save could not be read."
		return
	sv["deck_modes"] = MainMenu.saved_deck_modes(id)
	if page == "host":
		_end_lobby()
		page = ""
	lobby_role = "host"
	lobby_resume = sv
	open_page("host")
	_mark_active()


## The deck modes [host, guest] of saved series `id` (its per-seat choice, else its one deck mode for both).
static func saved_deck_modes(id: String) -> Array:
	var cfg = MenuSeriesPanel.read_save(id).get("cfg", {})
	if not (cfg is Dictionary):
		return ["starter", "starter"]
	var dm = cfg.get("deck_modes", null)
	if dm is Array and dm.size() == 2:
		return [str(dm[0]), str(dm[1])]
	var m := String(cfg.get("deck_mode", "starter"))
	return [m, m]


## The id of the saved series the shown lobby resumes ("" for a new series).
func lobby_resume_id() -> String:
	return String(lobby_resume.get("id", "")) if page == "host" else ""


## Shows page `p` (a PAGES key); "" returns to the top level.
func open_page(p: String) -> void:
	if p == "":
		_leave_page()
		return
	if not PAGES.has(p):
		return
	_close_cog()
	_menu_leaf = ""
	_set_center(null)
	if page == "host" and p != "host":
		_end_lobby()
	page = p
	_root_view.visible = false
	_free_children(_page_holder)
	page_view = _build_page(p)
	_page_holder.add_child(page_view)
	status_label.text = ""
	status_label.position = PAGE_STATUS_POS
	_show_view(page_view, true)
	if p == "host" and lobby_role == "host":
		lobby_opened.emit()


## Back to the top level from a page.
func _leave_page() -> void:
	if page == "host":
		_end_lobby()
	page = ""
	page_view = null
	_free_children(_page_holder)
	banners.clear()
	_root_view.visible = true
	status_label.text = ""
	status_label.position = STATUS_POS
	_showcase.visible = showcase_shown()
	_show_view(_root_view, true)


## Shows the Host Game page as the guest of a friend's lobby. Leaving it leaves the lobby and shows the Multiplayer page.
func open_guest_lobby() -> void:
	if page == "host":
		_end_lobby()
		page = ""
	lobby_role = "guest"
	open_page("host")


## The Host Game page was left: forgets its lobby and tells Main (lobby_closed).
func _end_lobby() -> void:
	var role := lobby_role
	lobby_role = "host"
	lobby_resume = {}
	lobby = null
	lobby_closed.emit(role)


## Shows lobby state `state` (NetSession.lobby_state()) on the Host Game page.
func set_lobby(state: LobbyState) -> void:
	if page == "host" and lobby != null and is_instance_valid(lobby):
		lobby.show_state(state)


## Starts a new series of kind `kind` (SavedGames.KIND_SERIES, KIND_ONLINE) by running `fn`; while one of that kind is
## saved it asks first, as the new one replaces it (SeriesStore keeps one per kind).
func _start_or_replace(kind: String, fn: Callable) -> void:
	if SavedGames.of_kind(SavedGames.entries(), kind).is_empty():
		fn.call()
		return
	ConfirmDialog.open(self, REPLACE_TITLE, "", "Replace", fn, "Keep series", "Series", "danger")


## Goes up one page (the crumb); at the top level closes the shown panel.
func back_out() -> void:
	Sfx.play("back")   # for Esc; one sound with the crumb's own click
	if page != "":
		open_page(String(PAGES[page][1]))
		return
	_menu_leaf = ""
	_set_center(null)
	_mark_active()


## Esc (and a panel's close): closes an open dialog, else the cog menu, else the shown top-level panel,
## else goes up one page (nothing at the top level).
func step_back() -> void:
	if dialog_open():
		_dialog.close()
		return
	if cog_menu_open():
		cog_menu.close()
		return
	if MenuCog.SECTION_PARENT.has(_menu_leaf):
		pick(String(MenuCog.SECTION_PARENT[_menu_leaf]))   # Credits goes back to Settings
		return
	if _menu_leaf != "":
		Sfx.play("back")
		_menu_leaf = ""
		_set_center(null)
		_mark_active()
	elif page != "":
		back_out()


func _close_cog() -> void:
	if cog_menu_open():
		cog_menu.close()


## True for the sections shown centred over the dimmed top level: the cog's and the profile chooser's.
static func is_cog_section(target: String) -> bool:
	return target in CENTRED_SECTIONS


## True while the showcase (the card fan and the saved game) shows: at the top level with no panel, or behind a centred
## section, dimmed with the rest of the menu.
func showcase_shown() -> bool:
	return _menu_leaf == "" or is_cog_section(_menu_leaf)


## True while anything modal is over the top level: a dialog (the profile chooser, the profile, the campaign's
## Options), the cog's dropdown, a centred section or a confirmation. The card fan holds still meanwhile.
func modal_open() -> bool:
	if dialog_open() or cog_menu_open() or is_cog_section(_menu_leaf):
		return true
	for c in get_children():
		if c is ConfirmDialog and not c.is_queued_for_deletion():
			return true
	return false


## Shows the showcase or hides it, and dims the view behind a centred section.
func _mark_active() -> void:
	_showcase.visible = showcase_shown()
	var dim := is_cog_section(_menu_leaf)
	if not _scrim.visible:
		if not dim:
			return
		_scrim.modulate.a = 0.0
	_scrim.visible = true
	var tw := UIStyle.fade(_scrim, 1.0 if dim else 0.0, 0.16)
	if dim:
		return
	if tw == null:
		_scrim.visible = false
	else:
		tw.tween_callback(_scrim.hide)


## Shows top-level content panel `panel` (or clears the area when null) with its own opening; the one it replaces fades out
## where it stood.
func _set_center(panel: Control) -> void:
	var had := false
	for ch in _menu_center.get_children():
		had = true
		_retire(ch as Control)
	if panel == null:
		if had:
			Sfx.play("panel_close")
		return
	if panel.has_signal(&"close_requested"):
		panel.connect(&"close_requested", step_back)
	if panel is StatsDialog:
		(panel as StatsDialog).show_in(_menu_center)
	elif panel is GiltModal:
		(panel as GiltModal).open(_menu_center)
	else:
		_menu_center.add_child(panel)
	Sfx.play("panel_open")


## Takes `old` out of the content area and lets it fade out where it stood (freed after).
func _retire(old: Control) -> void:
	_menu_center.remove_child(old)
	add_child(old)
	move_child(old, _menu_center.get_index() + 1)
	MenuLeaf.fade_away(old)


# ---------------------------------------------------------------- pages

## The crumb label of page `p`: the title of the page above, or "Main menu".
static func crumb_text(p: String) -> String:
	var up := String(PAGES[p][1])
	return String(PAGES[up][0]) if up != "" else "Main menu"


func _build_page(p: String) -> MenuPage:
	var view := MenuPage.new(String(PAGES[p][0]), crumb_text(p))
	view.back_pressed.connect(back_out)
	view.cog.handler = func(): toggle_cog_menu(view.cog)
	MainMenu.shop_link(view, gem_shop_requested.emit)
	banners.clear()
	match p:
		"play":
			_banner_row(view, ["tutorial", "solo", "online"], PLAY_BANNERS_POS, PLAY_BANNER_GAP, 308.0, Vector2(224, 258))
		"online":
			_banner_row(view, ["join", "host"], ONLINE_BANNERS_POS, ONLINE_BANNER_GAP, ONLINE_BANNER_W, ONLINE_ART)
		"solo":
			_banner_row(view, ["campaign", "bot"], ONLINE_BANNERS_POS, ONLINE_BANNER_GAP, ONLINE_BANNER_W, ONLINE_ART)
		"host", "bot", "tutorial", "campaign":
			var leaf := _leaf_panel("host_online" if p == "host" else p) as MenuLeaf
			leaf.close_requested.connect(step_back)
			leaf.open(view.content)
		"join":
			var fp := FriendsPanel.new(join_friend)
			view.content.add_child(fp)
	return view


## A row of banners `names` at `pos` (left, top), `gap` apart; each opens its page.
func _banner_row(view: MenuPage, names: Array, pos: Vector2, gap: int, w: float, art: Vector2) -> void:
	var row := HBoxContainer.new()
	row.name = "Banners"
	row.position = pos
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.content.add_child(row)
	var i := 0
	for n in names:
		var d: Dictionary = BANNERS[n]
		var b := GiltBanner.new(String(d["eyebrow"]), String(d["title"]), CardArt.texture_for({"id": int(d["art"])}),
			String(d["icon"]), String(d["desc"]), "", d["tint"], w, art)
		b.name = "Banner_" + n
		b.set_meta(Sfx.FAMILY_META, "primary")
		b.pressed.connect(pick.bind("@" + n))
		row.add_child(b)
		banners[n] = b
		if not UIStyle.reduce_motion and is_inside_tree():
			b.modulate.a = 0.0
			var tw := b.create_tween()
			tw.tween_interval(STAGGER * 2.0 * i)
			tw.tween_property(b, "modulate:a", 1.0, FADE_TIME * 1.5)
		i += 1


## Joins the game of Join Game row `f`: a hosting friend's lobby (without Steam the foot says why not) or a game on the
## local network.
func join_friend(f: Dictionary) -> void:
	if bool(f.get("lan", false)):
		lan_join_requested.emit(String(f["address"]), int(f["port"]))
		return
	if not SteamBridge.join_friend(f) and not SteamBridge.available():
		status_label.text = SteamBridge.describe()


# ---------------------------------------------------------------- content panels

## Content panel for `target` (null for an unknown target).
func _leaf_panel(target: String) -> Control:
	match target:
		"bot": return _bot_panel()
		"host_online": return _lobby_panel()
		"tutorial": return _tutorial_panel()
		"campaign": return _campaign_panel()
		"saves": return _saves_panel()
	return MenuCog.build_section(target, self)


func _bot_panel() -> BotPanel:
	var p := BotPanel.new(_options, keep_choices)
	rows = p.rows
	rows.changed.connect(series_options_changed.emit)
	p.start_pressed.connect(func(): _start_or_replace(SavedGames.KIND_SERIES, bot_requested.emit))
	return p


func _lobby_panel() -> LobbyPanel:
	lobby = LobbyPanel.new(_options, lobby_role, lobby_resume, keep_choices)
	rows = lobby.rows
	rows.changed.connect(series_options_changed.emit)
	lobby.invite_pressed.connect(steam_invite_requested.emit)
	lobby.ready_toggled.connect(lobby_ready_toggled.emit)
	lobby.lan_toggled.connect(host_lan_toggled.emit)
	lobby.notice.connect(func(text: String): status_label.text = text)
	if lobby_resume.is_empty():
		lobby.start_pressed.connect(func(): _start_or_replace(SavedGames.KIND_ONLINE, steam_host_requested.emit))
	else:
		lobby.start_pressed.connect(steam_host_requested.emit)
	return lobby


## The lessons; the panel fits them (rows of GiltLessonList.ROW_H, 8 apart).
func _tutorial_panel() -> MenuLeaf:
	var leaf := MenuLeaf.make("tutorial")
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := GiltLessonList.new(tutorial_requested.emit)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	leaf.body.add_child(sc)
	var n := list.rows.size()
	var r := leaf.rect
	r.size.y = minf(r.size.y, 28.0 + 41.0 + 18.0 + n * GiltLessonList.ROW_H + (n - 1) * 8.0 + 28.0 + 6.0)
	leaf.set_rect(r)
	return leaf


func _campaign_panel() -> CampaignPanel:
	_campaign_leaf = CampaignPanel.new()
	_campaign_leaf.options_pressed.connect(open_campaign_options)
	_campaign_leaf.start_pressed.connect(func(): campaign_new_requested.emit(campaign_seed))
	_campaign_leaf.continue_pressed.connect(campaign_resume_requested.emit)
	_campaign_leaf.abandon_pressed.connect(confirm_abandon_campaign)
	return _campaign_leaf


## Saved games: what can be continued, the most recently played first. The panel fits its rows.
func _saves_panel() -> MenuLeaf:
	var leaf := MenuLeaf.make("saves")
	leaf.body.add_theme_constant_override("separation", 10)
	SavedSeriesList.add_to(leaf.body, SavedGames.entries(), resume_game, delete_game)
	leaf.centre(true)
	return leaf


## Abandons the saved campaign run: banks its gems and deletes its save, rebuilds the top level (Continue follows the saves)
## and, on the Campaign page, puts the new-campaign panel in place of the run's.
func abandon_campaign() -> void:
	CampaignRun.abandon_saved()
	_build_root()
	_refresh_saves()
	if page != "campaign" or _campaign_leaf == null or not is_instance_valid(_campaign_leaf):
		return
	var old := _campaign_leaf
	var holder := old.get_parent()
	var leaf := _campaign_panel()
	leaf.close_requested.connect(step_back)
	if holder == null:
		old.queue_free()
		return
	holder.remove_child(old)
	old.queue_free()
	leaf.open(holder)


## Opens the campaign's Options dialog: the seed of the next new run (CampaignPanel.seed_dialog).
func open_campaign_options() -> GiltModal:
	var m := CampaignPanel.seed_dialog(campaign_seed, func(code: String): campaign_seed = code)
	_open_dialog(m)
	(m.find_child("Seed", true, false) as Control).grab_focus.call_deferred()
	return m
