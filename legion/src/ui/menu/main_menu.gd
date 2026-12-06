class_name MainMenu
extends Control
## The main menu (Gilt redesign, owner 5 Dec 2026, and the owner's feedback of 6 Dec 2026: M1-M9,
## designs main-menu.png, play.png, online.png, host-game.png, join-game.png). Two kinds of view over
## the menu painting (GiltBackdrop "menu"):
##
## - The top level: the top bar (placeholder coins, the player's name, placeholder rank and round
##   avatar, the cog), the LEGION title block with "RISE OF THE ORDER" under it, the Continue Series
##   banner (only while a series is saved: it resumes the newest), the items Play, Decks and Quit (no
##   sub lines), the identity foot, and on the right three fanned cards and, while a series is saved,
##   the Current Series panel (clicking it lists every saved series). The cog opens a small dropdown:
##   Settings, Customisation, Statistics, Credits; each opens its panel at the right of the top level.
## - A page (MenuPage): Play (banners Tutorial, Versus Bot, Online), Online (Host Game, Join Game),
##   Host Game and Versus Bot (the series set-up panel), Join Game (the friends list) and Tutorial (the
##   lessons). Each has the small wordmark, a crumb to the page above and the page title.
##
## Hot-seat, Host LAN and Join LAN are no longer offered (owner M9); their panels are still built by
## `_leaf_panel` for tests and dev drivers. Edits the shared SessionOptions; everything that leaves the
## menu is a signal handled by Main.
##
## Esc (Main forwards it to step_back) closes the cog menu or the shown panel, else goes up one page.

## Emitted when a game against the bot is chosen.
signal bot_requested
## Emitted when a hot-seat game is chosen (dev drivers and tests only since M9).
signal hotseat_requested
## Emitted to host a LAN game on a port (dev drivers and tests only since M9).
signal lan_host_requested(port: int)
## Emitted to join a LAN game (dev drivers and tests only since M9).
signal lan_join_requested(host: String, port: int)
## Emitted to start the lobby's series (Host Lobby; enabled once a guest has joined and is ready).
signal steam_host_requested
## Emitted to open Steam's invite dialog for the open lobby (the Open Seat, owner M6). The player stays on
## the Host Game screen.
signal steam_invite_requested
## Emitted when the Host Game screen opens as the host: Main opens the friends-only lobby at once
## (owner, 6 Dec 2026), so friends can join from their Join Game screen.
signal lobby_opened
## Emitted when the Host Game screen is left (close, crumb, Esc, another page) as `role` "host" or
## "guest": Main leaves the lobby.
signal lobby_closed(role: String)
## Emitted when the guest presses Ready up (`on` true) or Unready (false).
signal lobby_ready_toggled(on: bool)
## Emitted to resume a saved series.
signal resume_requested(id: String, mode: String)
## Emitted to delete a saved series.
signal delete_save_requested(id: String)
## Emitted to open the Decks page on its Decks tab (the Decks item, owner M4).
signal decks_requested
## Emitted to open the deck builder (the Decks page).
signal deck_builder_requested
## Emitted to open the card list.
signal card_list_requested
## Emitted to start the guided tutorial at lesson `lesson` (F03-15).
signal tutorial_requested(lesson: int)
## Emitted when the series length or deck mode changes.
signal series_options_changed

## The top level's items [label, target] (owner M2-M4: no Options, Decks and Collection merged into
## Decks). "resume" is the Continue Series banner, shown only while a series is saved.
const ROOT_ITEMS := [["Continue series", "resume"], ["Play", "@play"], ["Decks", "decks"], ["Quit", "quit"]]
## The cog's dropdown (owner M5): [label, target, icon].
const COG_ITEMS := [["Settings", "settings", "settings"], ["Customisation", "customisation", "image"],
	["Statistics", "stats", "trophy"], ["Credits", "credits", "scroll"]]
## The pages: name -> [title, the page the crumb returns to ("" = the top level)].
const PAGES := {
	"play": ["Play", ""], "online": ["Online", "play"], "host": ["Host Game", "online"],
	"join": ["Join Game", "online"], "bot": ["Versus Bot", "play"], "tutorial": ["Tutorial", "play"],
}
## Top-level item offered first to a profile that has not played yet (F04-09); opens lesson 1.
const PLAY_TUTORIAL_ITEM := ["Tutorial", "play_tutorial"]   # P batch (owner, 18 Nov): one word

## Layout of the top level (main-menu.png, 1600 x 1000; the tagline now sits under the wordmark).
const TITLE_POS := Vector2(120, 186)
const LOGO_PX := 112
const TAGLINE_PX := 21
const RULE_W := 440.0
const MENU_POS := Vector2(120, 400)
const MENU_W := 440.0
const MENU_GAP := 6
const CONTINUE_SIZE := Vector2(400, 76)
const CONTINUE_GAP := 14
const ITEM_PX := 22
const FOOT_POS := Vector2(120, 948)
const STATUS_POS := Vector2(120, 918)
const PAGE_STATUS_POS := Vector2(56, 900)
const SERIES_POS := Vector2(850, 740)

## The banners of the Play and Online pages (play.png, online.png): the card whose art each shows,
## its icon, eyebrow, description and tint. Art by card id (assets/art/cards/<id>.webp).
const BANNERS := {
	"tutorial": {"eyebrow": "Learn", "title": "Tutorial", "art": 16, "icon": "graduation-cap", "tint": Color("7bd08f"),
		"desc": "Learn the field, AP and combat in a guided duel."},
	"bot": {"eyebrow": "Solo", "title": "Versus Bot", "art": 40, "icon": "swords", "tint": Color("e8c25a"),
		"desc": "Practise a full series against the AI, with your own deck or a draft."},
	"online": {"eyebrow": "Steam", "title": "Online", "art": 97, "icon": "globe", "tint": Color("5aa8e6"),
		"desc": "Host a lobby or join a friend's game for a best-of series."},
	"host": {"eyebrow": "Create a lobby", "title": "Host Game", "art": 181, "icon": "flag", "tint": Color("e8c25a"),
		"desc": "Open a lobby, set the series rules and invite a friend."},
	"join": {"eyebrow": "Find a lobby", "title": "Join Game", "art": 207, "icon": "users", "tint": Color("7bd08f"),
		"desc": "Join a friend's lobby from your friends list."},
}
## Play page banners: left edge, top, gap (play.png); Online page: the wider banners (online.png).
const PLAY_BANNERS_POS := Vector2(310, 199)
const PLAY_BANNER_GAP := 28
const ONLINE_BANNERS_POS := Vector2(422, 196)
const ONLINE_BANNER_GAP := 40
const ONLINE_BANNER_W := 358.0
const ONLINE_ART := Vector2(274, 274)

## Content panel rects (the designs'); every cog section is OPTIONS_PANEL_W wide.
const LEAF_RECTS := {
	"settings": Rect2(620, 160, 920, 680), "credits": Rect2(620, 160, 920, 680),
	"customisation": Rect2(620, 70, 920, 860), "stats": Rect2(620, 150, 920, 700),
	"host_online": Rect2(410, 192, 780, 675), "bot": Rect2(410, 192, 780, 675), "hotseat": Rect2(700, 150, 780, 700),
	"host_lan": Rect2(700, 150, 780, 700), "tutorial": Rect2(410, 192, 780, 675), "join_lan": Rect2(700, 300, 780, 400),
	"saves": Rect2(760, 150, 780, 700),
}
const OPTIONS_PANEL_W := 920.0
## The cog's sections open centred over the dimmed top level (their design rects sit at x 620, beside
## the old side nav; the 112 px title would run under them): the content area moves by this much.
const COG_SHIFT := Vector2(-280, 0)
const OPTIONS_LEAVES := ["settings", "customisation", "credits"]
## Each panel's eyebrow: [section, context] ("CONTINUE · SAVED SERIES"). The cog's sections show the
## context only (Options is no longer a section, owner M2); the page panels have none (host-game.png):
## the page title above already says where the player is.
const LEAF_TAGS := {
	"hotseat": ["Play", "This screen"], "host_lan": ["Play", "LAN"], "join_lan": ["Play", "LAN"],
	"saves": ["Continue", "Saved series"], "settings": ["", "This device"],
	"customisation": ["", "Table & cards"], "credits": ["", "Assets & licences"],
	"host_online": ["", ""], "bot": ["", ""], "tutorial": ["", ""],
}
const LEAF_TITLES := {
	"bot": "Versus Bot", "hotseat": "Hot-seat", "host_lan": "Host LAN", "join_lan": "Join LAN",
	"host_online": "Host Game", "tutorial": "Lessons", "saves": "Saved Series", "settings": "Settings",
	"customisation": "Customisation", "credits": "Credits",
}
## Third-party asset credits shown under Credits (data/credits.json).
const CREDITS_PATH := "res://data/credits.json"
## Credits body size, colour and leading (final review #12), the gap between paragraphs and above a
## section heading.
const CREDITS_PX := 16
const CREDITS_COLOR := Color("ddd3bf")
const CREDITS_LEADING := 5
const CREDITS_LINE_GAP := 4
const CREDITS_HEAD_GAP := 20
## Primary start buttons (host-game.png "Host Lobby").
const START_SIZE := Vector2(300, 57)
## View cross-fade and the per-item stagger of a view's items.
const FADE_TIME := 0.2
const STAGGER := 0.035

## The menu backdrop (static, J2: never animates its transform). Its child 0 is the painting.
var backdrop: Control
## Notices from Main (a failed Steam action, an unreadable save), at the foot of either view.
var status_label: Label
var top_bar: GiltTopBar
## The cog of the top bar and its dropdown while open (else null).
var cog: GiltIconButton
var cog_menu: GiltDropdown
var card_fan: MenuCardFan
var series_panel: MenuSeriesPanel
var continue_button: GiltButton
## The shown page ("" = the top level) and its view (null at the top level).
var page := ""
var page_view: MenuPage
## The banners of the shown Play / Online page by name ("tutorial", "bot", "online", "host", "join").
var banners := {}
## The Host Game screen's lobby (owner, 6 Dec 2026): "host" (this player hosts) or "guest" (this player
## joined a friend's lobby: the host's settings read-only, Ready up), the seats (left: the host; right:
## the open seat / the guest), the footer button (Host Lobby / Ready up) and the last state set_lobby got.
var lobby_role := "host"
var lobby_host_seat: GiltSeat
var lobby_seat: GiltSeat
var lobby_button: GiltButton
var lobby_state: Dictionary = {}

var _options: SessionOptions
var _menu_leaf: String = ""
## The top level's items (the Continue banner and the MenuItems).
var _menu_list: VBoxContainer
## Holds the shown top-level content panel (a MenuLeaf) or nothing.
var _menu_center: Control
var _root_view: Control
var _page_holder: Control
var _showcase: Control
## Dims the top level behind a cog section (and its fade).
var _scrim: ColorRect
var _scrim_tw: Tween
## The Best of and Decks pickers of the last series panel built (the lobby locks them for a guest).
var _rows_best_of: GiltSegments
var _rows_decks: DeckModePicker


func _init(options: SessionOptions) -> void:
	_options = options
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.install_button_sounds()
	_build()


func _ready() -> void:
	# Friends see the player in Legion's menus (owner Q2).
	SteamBridge.set_presence("online")


func _build() -> void:
	backdrop = _full("Backdrop")
	backdrop.add_child(GiltBackdrop.new("menu"))
	add_child(backdrop)
	_root_view = _full("RootView")
	add_child(_root_view)
	_showcase = _full("Showcase")
	_root_view.add_child(_showcase)
	top_bar = _top_bar()
	_root_view.add_child(top_bar)
	var title := GiltLogo.block(LOGO_PX, TAGLINE_PX, RULE_W, 0.0, 14.0, 10)
	MainMenu.seat_logo(title, LOGO_PX)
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
	var foot := identity_block()
	foot.position = FOOT_POS - Vector2(0, (foot.get_child_count() - 1) * 19.0)
	_root_view.add_child(foot)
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


## The design sets the wordmark with a line height equal to its size (CSS 112px/112px): the glyphs
## sit higher in their box than a Label puts them. Raises the wordmark of logo block `block` (GiltLogo
## draws at the font's own line height) so its caps land where the design's do; the rule stays.
static func seat_logo(block: Control, px: int) -> void:
	var logo := block.get_node_or_null("Logo")
	if logo == null:
		return
	var f := Gilt.heading_font(10.0, 700)
	var lift := roundf((f.get_height(px) - px) / 2.0)
	for c in logo.get_children():
		(c as Control).position.y -= lift


static func _full(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The top bar: no season line (owner); the placeholder coins, a hairline, the player's name over the
## placeholder rank with the round avatar, and the cog (opens the cog menu, owner M5).
func _top_bar() -> GiltTopBar:
	var tb := GiltTopBar.new("", "", false)
	tb.back_button.visible = false
	var acct := HBoxContainer.new()
	acct.name = "Account"
	acct.add_theme_constant_override("separation", 28)
	acct.mouse_filter = Control.MOUSE_FILTER_PASS
	var coins := GiltTopBar.coins()
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acct.add_child(coins)
	var sep := ColorRect.new()
	sep.name = "Sep"
	sep.color = Gilt.LINE
	sep.custom_minimum_size = Vector2(1, 28)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acct.add_child(sep)
	var prof := HBoxContainer.new()
	prof.name = "Profile"
	prof.add_theme_constant_override("separation", 12)
	prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", 2)
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Gilt.heading(PlayerProfile.display_name(), 16, Gilt.IVORY, 1.0, false)
	nm.name = "PlayerName"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	txt.add_child(nm)
	var rk := Gilt.eyebrow(PlayerProfile.RANK_TEXT, 13, Gilt.GOLD, 1.5)
	rk.name = "Rank"
	rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	txt.add_child(rk)
	prof.add_child(txt)
	var av := GiltAvatar.new(PlayerProfile.avatar(), 44.0)
	av.name = "Avatar"
	prof.add_child(av)
	prof.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acct.add_child(prof)
	cog = GiltIconButton.new("settings", 20.0)
	cog.name = "SettingsGear"
	cog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cog.pressed.connect(toggle_cog_menu)
	acct.add_child(cog)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 4)   # the design's 56 px inset (the bar keeps 48)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(acct)
	tb.right_box.add_child(m)
	# GiltTopBar lays its slots out on resize only; place the slot again once its content is measured.
	tb.right_box.minimum_size_changed.connect(func(): tb._layout.call_deferred())
	tb._layout.call_deferred()
	return tb


## The identity foot of the top level and of every page (play.png "Logged in as Fergus · v0.9.4"):
## with Steam up, who is logged in and the build version on one line; without Steam, why it is off and
## the version (F1, owner feedback 20 Oct). The persona is read live, never stored.
static func identity_block() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "IdentityBlock"
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ver := "v%s" % SteamBridge.build_version()
	if SteamBridge.available():
		var who := Gilt.eyebrow("Logged in as %s  ·  %s" % [SteamBridge.persona(), ver], 13, Gilt.DIM, 2.0)
		who.name = "LoggedIn"
		box.add_child(who)
		return box
	var msg := Gilt.eyebrow(SteamBridge.describe(), 13, Gilt.DIM, 1.0)
	msg.name = "SteamState"
	box.add_child(msg)
	var v := Gilt.eyebrow(ver, 13, Gilt.DIM, 2.0)
	v.name = "BuildVersion"
	box.add_child(v)
	return box


# ---------------------------------------------------------------- the top level

## The top level: Continue (while a series is saved), the items, the showcase and the series panel.
func _build_root() -> void:
	_free_children(_menu_list)
	_free_children(_showcase)
	var saves := SeriesStore.list()
	continue_button = null
	series_panel = null
	for it in root_items(saves):
		var target := String(it[1])
		if target == "resume":
			continue_button = GiltButton.new("Continue series", "primary", "", 22)
			continue_button.name = "Continue"
			continue_button.track = 4.0
			continue_button.custom_minimum_size = CONTINUE_SIZE
			continue_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			continue_button.set_meta(Sfx.FAMILY_META, "primary")
			continue_button.pressed.connect(func(): pick("resume"))
			_menu_list.add_child(continue_button)
			var gap := Control.new()
			gap.name = "ContinueGap"
			gap.custom_minimum_size = Vector2(10, CONTINUE_GAP)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_menu_list.add_child(gap)
			continue
		var mi := MenuItem.new(String(it[0]), ITEM_PX, false)
		mi.custom_minimum_size.x = MENU_W
		mi.pressed.connect(func(): pick(target))
		_menu_list.add_child(mi)
	var newest := String(saves[0]["id"]) if not saves.is_empty() else ""
	card_fan = MenuCardFan.new(MenuCardFan.showcase_ids(newest))
	_showcase.add_child(card_fan)
	if not saves.is_empty():
		series_panel = MenuSeriesPanel.new(saves[0], saves.size())
		series_panel.position = SERIES_POS
		series_panel.pressed.connect(func(): pick("saves"))
		_showcase.add_child(series_panel)
	_showcase.visible = _menu_leaf == ""


## The top level's items for `saves`: Continue while a series is saved, Tutorial first for a profile
## that has not played (F04-09), then Play, Decks and Quit.
func root_items(saves: Array) -> Array:
	var items: Array = []
	for it in ROOT_ITEMS:
		if it[1] == "resume" and saves.is_empty():
			continue
		items.append(it)
	if not PlayerProgress.has_played():
		var at := 1 if (not items.is_empty() and items[0][1] == "resume") else 0
		items.insert(at, PLAY_TUTORIAL_ITEM)
	return items


## "Single game" / "Best of 3".
static func best_of_text(n: int) -> String:
	return "Single game" if n <= 1 else "Best of %d" % n


## The top level's MenuItems in order (the Continue banner excluded).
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


# ---------------------------------------------------------------- the cog menu (owner M5)

## Opens the cog's dropdown (or closes it when open).
func toggle_cog_menu() -> void:
	if cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open():
		cog_menu.close()
		return
	cog_menu = GiltDropdown.new(COG_ITEMS)
	cog_menu.name = "CogMenu"
	cog_menu.chosen.connect(pick)
	cog_menu.open_at(self, cog.get_global_rect() if cog.is_inside_tree() else Rect2(1520, 22, 28, 28))


## True while the cog's dropdown is open.
func cog_menu_open() -> bool:
	return cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open()


## Opens Settings at the top level (the cog menu's first item).
func open_settings() -> void:
	pick("settings")


# ---------------------------------------------------------------- navigation

## Chooses menu target `target`: "@<page>" opens a page, "resume" continues the newest saved series,
## "decks" / "quit" / "cards" / "builder" / "play_tutorial" act, "invite" hosts and invites, any other
## target shows its content panel (at the top level for the cog's sections and the saved series).
func pick(target: String) -> void:
	# F25: the item's own click is the sound (Sfx's button hook).
	_close_cog()
	if target.begins_with("@"):
		open_page(target.substr(1))
		return
	match target:
		"quit":
			get_tree().quit()
		"decks":
			decks_requested.emit()
		"builder":
			deck_builder_requested.emit()
		"cards":
			card_list_requested.emit()
		"play_tutorial":
			tutorial_requested.emit(0)
		"resume":
			var saves := SeriesStore.list()
			if not saves.is_empty():
				resume_requested.emit(String(saves[0]["id"]), String(saves[0].get("mode", SavedSeriesList.DEFAULT_MODE)))
		"invite":
			steam_invite_requested.emit()
		"host_online":
			open_page("host")
		"join_online":
			open_page("join")
		"bot", "tutorial":
			open_page(target)
		_:
			var panel := _leaf_panel(target)
			if panel == null:
				return
			if page != "":
				_leave_page()
			_menu_leaf = target
			_mark_active()
			_set_center(panel, is_cog_section(target))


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
	_showcase.visible = _menu_leaf == ""
	_show_view(_root_view, true)


## Shows the Host Game screen as the guest of a friend's lobby (joined by a Steam invite, Steam's "Join
## Game" or Join Game's Join): the host's Best of and Decks read-only, the host's seat and yours, Ready
## up. Leaving it (close, crumb, Esc) leaves the lobby and shows the Online page.
func open_guest_lobby() -> void:
	if page == "host":
		_end_lobby()
		page = ""
	lobby_role = "guest"
	open_page("host")


## The Host Game screen was left: forget the lobby's controls and tell Main (lobby_closed).
func _end_lobby() -> void:
	var role := lobby_role
	lobby_role = "host"
	lobby_state = {}
	lobby_host_seat = null
	lobby_seat = null
	lobby_button = null
	lobby_closed.emit(role)


## Shows lobby state `state` (NetSession.lobby_state(), plus "steam": false when Steam is off) on the
## Host Game screen. Host: the open seat becomes the guest (name, avatar, the ready tick) and Host Lobby
## enables once they are ready; Steam off leaves the seat and the button disabled. Guest: the host's seat,
## the host's settings (read-only, live), the ready tick on your seat and Ready up / Unready.
func set_lobby(state: Dictionary) -> void:
	lobby_state = state
	if page != "host" or lobby_seat == null or not is_instance_valid(lobby_seat):
		return
	var ready_now := bool(state.get("guest_ready", false))
	if lobby_role == "guest":
		var connected := bool(state.get("connected", false))
		var hn := String(state.get("host_name", ""))
		if connected:
			lobby_host_seat.set_player(hn if hn != "" else "Host", "Host  ·  %s" % PlayerProfile.RANK_SHORT, state.get("host_avatar"), "user")
		else:
			lobby_host_seat.set_player(hn if hn != "" else "Host", "Connecting…", state.get("host_avatar"), "loader", true)
		if bool(state.get("spectator", false)):
			var gn := String(state.get("guest_name", ""))
			lobby_seat.set_player(gn if bool(state.get("guest_joined", false)) else "Open Seat", "", null, "user", not bool(state.get("guest_joined", false)))
		lobby_seat.ready_mark = connected and ready_now
		lock_series_rows(int(state.get("best_of", 0)), String(state.get("deck_mode", "")), connected)
		lobby_button.text = "Unready" if ready_now else "Ready up"
		lobby_button.disabled = not connected or bool(state.get("spectator", false))
		return
	var steam := bool(state.get("steam", true))
	if bool(state.get("guest_joined", false)):
		var gname := String(state.get("guest_name", ""))
		lobby_seat.set_player(gname if gname != "" else "Guest", "Guest  ·  %s" % PlayerProfile.RANK_SHORT, state.get("guest_avatar"), "user")
		lobby_seat.clickable = false
	else:
		lobby_seat.set_player("Open Seat", "Invite a friend", null, "user-plus", true)
		lobby_seat.clickable = steam
	lobby_seat.ready_mark = bool(state.get("guest_joined", false)) and ready_now
	lobby_seat.modulate.a = 1.0 if steam else 0.42   # GiltButton's disabled fade
	lobby_button.disabled = not (steam and bool(state.get("can_start", false)))


## Guest: shows the host's Best of `best_of` and Decks `deck_mode` and locks both pickers (the host's
## choice stays lit, the other options fade; nothing takes clicks). Before the host's lobby arrives
## (`known` false) every option fades.
func lock_series_rows(best_of: int, deck_mode: String, known: bool) -> void:
	if _rows_best_of == null or not is_instance_valid(_rows_best_of):
		return
	var bi := SessionOptions.BEST_OF_CHOICES.find(best_of)
	if bi >= 0:
		_rows_best_of.select(bi)
	if deck_mode != "":
		_rows_decks.select(0 if deck_mode == "starter" else 1)
	for i in _rows_best_of.buttons.size():
		var b := _rows_best_of.buttons[i]
		b.disabled = not known or i != _rows_best_of.selected
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE
	for i in _rows_decks.buttons.size():
		var t := _rows_decks.buttons[i]
		t.disabled = true
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.focus_mode = Control.FOCUS_NONE
		t.chosen = known and i == _rows_decks.selected
		t.modulate.a = 1.0 if t.chosen else 0.42


## Goes up one page (the crumb); at the top level closes the shown panel.
func back_out() -> void:
	Sfx.play("back")   # F22: the crumb and Esc; coalesced with the crumb's own click
	if page != "":
		open_page(String(PAGES[page][1]))
		return
	_menu_leaf = ""
	_set_center(null)
	_mark_active()


## Esc (and a panel's close): closes the cog menu, else the shown top-level panel, else goes up one
## page (nothing at the top level).
func step_back() -> void:
	if cog_menu_open():
		cog_menu.close()
		return
	if _menu_leaf != "":
		Sfx.play("back")   # F22
		_menu_leaf = ""
		_set_center(null)
		_mark_active()
	elif page != "":
		back_out()


func _close_cog() -> void:
	if cog_menu_open():
		cog_menu.close()


## True for the cog's sections (shown centred over the dimmed top level).
static func is_cog_section(target: String) -> bool:
	for it in COG_ITEMS:
		if String(it[1]) == target:
			return true
	return false


## At the top level hides the showcase while a panel is shown, and dims the top level behind a cog
## section.
func _mark_active() -> void:
	if _showcase != null:
		_showcase.visible = _menu_leaf == ""
	var dim := is_cog_section(_menu_leaf)
	if _scrim_tw != null and _scrim_tw.is_valid():
		_scrim_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_scrim.modulate.a = 1.0
		_scrim.visible = dim
		return
	if not dim and not _scrim.visible:
		return
	if dim and not _scrim.visible:
		_scrim.modulate.a = 0.0
	_scrim.visible = true
	_scrim_tw = _scrim.create_tween()
	_scrim_tw.tween_property(_scrim, "modulate:a", 1.0 if dim else 0.0, UIStyle.dur(0.16))
	if not dim:
		_scrim_tw.tween_callback(func(): _scrim.visible = false)


## Shows top-level content panel `panel` (or clears the area when null), moved by COG_SHIFT when
## `centred`. The panel opens with the Gilt modal's fade and settle; the one it replaces fades out
## where it stood.
func _set_center(panel: Control, centred: bool = false) -> void:
	var had := false
	for ch in _menu_center.get_children():
		had = true
		_retire(ch as Control)
	_menu_center.position = COG_SHIFT if centred else Vector2.ZERO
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
	if old == null:
		return
	var at := _menu_center.position
	_menu_center.remove_child(old)
	if UIStyle.reduce_motion or not is_inside_tree():
		old.queue_free()
		return
	add_child(old)
	old.position += at
	move_child(old, _menu_center.get_index() + 1)
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in old.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.set_process_unhandled_input(false)
	old.set_process_input(false)
	var tw := old.create_tween()
	tw.tween_property(old, "modulate:a", 0.0, UIStyle.dur(0.12))
	tw.tween_callback(old.queue_free)


# ---------------------------------------------------------------- pages

## The crumb label of page `p`: the title of the page above, or "Main menu".
static func crumb_text(p: String) -> String:
	var up := String(PAGES[p][1])
	return String(PAGES[up][0]) if up != "" else "Main menu"


func _build_page(p: String) -> MenuPage:
	var view := MenuPage.new(String(PAGES[p][0]), crumb_text(p))
	view.back_pressed.connect(back_out)
	banners.clear()
	match p:
		"play":
			_banner_row(view, ["tutorial", "bot", "online"], PLAY_BANNERS_POS, PLAY_BANNER_GAP, 308.0, Vector2(224, 258))
		"online":
			_banner_row(view, ["host", "join"], ONLINE_BANNERS_POS, ONLINE_BANNER_GAP, ONLINE_BANNER_W, ONLINE_ART)
		"host", "bot", "tutorial":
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
		var b := GiltBanner.new(String(d["eyebrow"]), String(d["title"]), MainMenu.card_art(int(d["art"])),
			String(d["icon"]), String(d["desc"]), banner_footer(n), d["tint"], w, art)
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


## The art texture of card `id` (null when it has none).
static func card_art(id: int) -> Texture2D:
	var p := CardArt.path_for(id)
	return load(p) if ResourceLoader.exists(p) else null


## The live line at the foot of banner `n` (owner Q3: real data).
func banner_footer(n: String) -> String:
	match n:
		"tutorial":
			return tutorial_line()
		"bot":
			var r := bot_record()
			return "Record %d – %d" % [r[0], r[1]]
		"online", "host":
			return friends_line(FriendsPanel.online_of(SteamBridge.friends()).size(), "online")
		"join":
			var hosting := SteamBridge.friends().filter(func(f): return int(f.get("lobby_id", 0)) != 0).size()
			return friends_line(hosting, "hosting")
	return ""


## "Recommended first" until a lesson is done, then how many of the lessons are done.
static func tutorial_line() -> String:
	var ls := TutorialLessons.all()
	var done := 0
	for l in ls:
		if TutorialProgress.is_done(String(l.get("id", ""))):
			done += 1
	if done == 0:
		return "Recommended first"
	return "%d of %d lessons done" % [done, ls.size()]


## The player's duels against the bot as [won, lost] (PlayerStats; unfinished or drawn duels aside).
static func bot_record(data: Dictionary = {}) -> Array:
	if data.is_empty():
		data = PlayerStats.load_data()
	var w := 0
	var l := 0
	for d in data.get("duels", []):
		if String(d.get("mode", "")) != "bot" or d.get("won") == null:
			continue
		if d.get("won") == true:
			w += 1
		else:
			l += 1
	return [w, l]


## "No friends online" / "1 friend online" / "3 friends online" (`what` = "online", "hosting").
static func friends_line(n: int, what: String) -> String:
	if n == 0:
		return "No friends %s" % what
	return "%d friend%s %s" % [n, "" if n == 1 else "s", what]


## Joins hosting friend `f`'s lobby (Join Game's JOIN); without Steam the foot says why not.
func join_friend(f: Dictionary) -> void:
	if not SteamBridge.join_friend(f) and not SteamBridge.available():
		status_label.text = SteamBridge.describe()


# ---------------------------------------------------------------- content panels

## The [section, context] eyebrow of panel `target`.
static func leaf_tags(target: String) -> Array:
	var t: Array = LEAF_TAGS.get(target, ["Main menu", ""])
	return [String(t[0]), String(t[1])]


## A content panel for `target` at its design rect with its eyebrow and title.
static func _leaf(target: String) -> MenuLeaf:
	var tags := leaf_tags(target)
	var eb := "  ·  ".join(PackedStringArray(tags.filter(func(t): return String(t) != "")))
	var leaf := MenuLeaf.new(eb, String(LEAF_TITLES.get(target, target.capitalize())), LEAF_RECTS.get(target, Rect2(700, 150, 780, 700)))
	leaf.name = "Leaf_" + target
	return leaf


## Content panel for `target` (null for an unknown target).
func _leaf_panel(target: String) -> Control:
	var leaf: MenuLeaf
	match target:
		"bot":
			# Versus Bot (owner M8): the Host Game panel's look (host-game.png) with the bot's seat.
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			leaf.body.add_child(_seats(_you_seat(), GiltSeat.new("Bot", "", null, "swords")))
			_bot_deck_box(leaf)
			_footer_start(leaf, "Start series", bot_requested.emit, false)
		"hotseat":
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			var names: Array = _options.series.get("names", ["Player 1", "Player 2"])
			leaf.body.add_child(_seats(GiltSeat.new(String(names[0]), "", null, "user"), GiltSeat.new(String(names[1]), "", null, "user")))
			var pv := _check("Privacy screen between turns", _options.privacy, func(on): _options.privacy = on)
			pv.name = "Privacy"
			leaf.footer.add_child(pv)
			_footer_start(leaf, "Start series", hotseat_requested.emit)
		"host_lan":
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			leaf.body.add_child(_seats(_you_seat("Host"), GiltSeat.new("Open Seat", "", null, "user-plus", true)))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			var addr := GiltField.new("", "wifi", 320.0)
			addr.name = "Address"
			addr.editable = false
			addr.set_value(local_address())
			addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(addr)
			var port := GiltField.new(str(SessionOptions.DEFAULT_LAN_PORT), "link", 160.0)
			port.name = "Port"
			port.set_value(_options.lan_addr.split(":")[-1])
			row.add_child(port)
			leaf.body.add_child(_field("Address and port", row))
			_footer_start(leaf, "Host series", func(): lan_host_requested.emit(int(port.text) if port.text.is_valid_int() else SessionOptions.DEFAULT_LAN_PORT))
		"join_lan":
			leaf = _leaf(target)
			var addr := GiltField.new(SessionOptions.DEFAULT_LAN_ADDR.replace("127.0.0.1", "192.168.1.20"), "wifi", 600.0)
			addr.name = "Address"
			addr.set_value(_options.lan_addr)
			addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(_field("Host address", addr))
			var join := func():
				_options.lan_addr = addr.text
				var hp := addr.text.split(":")
				lan_join_requested.emit(hp[0], int(hp[1]) if hp.size() > 1 else SessionOptions.DEFAULT_LAN_PORT)
			addr.text_submitted.connect(func(_t): join.call())
			_footer_start(leaf, "Join", join)
		"host_online":
			# Host Game (host-game.png; owner M6, M7, Q1 and the lobby of 6 Dec 2026): Best of, Decks,
			# the seats, the footer button. The lobby is open while this screen shows (Main). Host: the
			# Open Seat opens Steam's invite dialog and becomes the guest once they join; Host Lobby
			# enables once the guest is ready. Guest (lobby_role "guest"): the host's settings
			# read-only, the host's seat and yours, Ready up. Friends-only: no public toggle; the close
			# button at the top is the only way out (no Cancel).
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			if lobby_role == "guest":
				lobby_host_seat = GiltSeat.new("Host", "Connecting…", null, "loader", true)
				lobby_host_seat.name = "HostSeat"
				lobby_seat = _you_seat("Guest")
				leaf.body.add_child(_seats(lobby_host_seat, lobby_seat))
				lobby_button = _footer_start(leaf, "Ready up", func():
					lobby_ready_toggled.emit(not bool(lobby_state.get("guest_ready", false))), false)
				lobby_button.name = "ReadyUp"
				lock_series_rows(0, "", false)
			else:
				lobby_host_seat = _you_seat("Host")
				lobby_seat = GiltSeat.new("Open Seat", "Invite a friend", null, "user-plus", true)
				lobby_seat.name = "OpenSeat"
				lobby_seat.clickable = true
				lobby_seat.pressed.connect(pick.bind("invite"))
				leaf.body.add_child(_seats(lobby_host_seat, lobby_seat))
				lobby_button = _footer_start(leaf, "Host lobby", steam_host_requested.emit, false)
			lobby_button.disabled = true
		"tutorial":
			leaf = _leaf(target)
			var sc := ScrollContainer.new()
			sc.name = "Scroll"
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var list := GiltLessonList.new(tutorial_requested.emit)
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.add_child(list)
			leaf.body.add_child(sc)
			# The panel fits its lessons (rows of GiltLessonList.ROW_H, 8 apart).
			var n := list.rows.size()
			var r: Rect2 = LEAF_RECTS["tutorial"]
			r.size.y = minf(r.size.y, 28.0 + 41.0 + 18.0 + 10.0 + 18.0 + n * GiltLessonList.ROW_H + (n - 1) * 8.0 + 28.0 + 6.0)
			leaf.set_rect(r)
		"saves":
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 10)
			var saves := SeriesStore.list()
			SavedSeriesList.add_to(leaf.body, saves, resume_requested.emit, delete_save_requested.emit)
			leaf.add_footer_spacer()
			leaf.add_close()
			# The list fits its saves (at most SavedSeriesList.MAX_SHOWN rows).
			var n := clampi(saves.size(), 1, SavedSeriesList.MAX_SHOWN)
			var r: Rect2 = LEAF_RECTS["saves"]
			r.size.y = minf(r.size.y, 133.0 + n * SavedSeriesList.ROW_H + (n - 1) * 10.0 + 18.0 + 48.0 + 28.0 + 48.0)
			leaf.set_rect(r)
		"settings":
			leaf = _leaf(target)
			var form := SettingsForm.new(Callable(), [{"key": "privacy", "text": "Privacy screen between turns (hot-seat)",
					"on": _options.privacy, "toggled": func(on): _options.privacy = on, "default": true}])
			form.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(form)
			leaf.add_footer_spacer()
			var d := GiltButton.new("Defaults", "secondary", "rotate-ccw")
			d.name = "Defaults"
			d.pressed.connect(form.reset_defaults)
			leaf.footer.add_child(d)
			leaf.add_close()
		"customisation":
			leaf = _leaf(target)
			var cp := CustomisationPanel.new()
			cp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(cp)
			_fit_customisation(leaf, cp)
			leaf.add_footer_spacer()
			var pv := GiltButton.new("Preview table", "secondary", "eye")
			pv.name = "PreviewTable"
			pv.pressed.connect(func(): TablePreview.new().open(self))
			leaf.footer.add_child(pv)
			leaf.add_close()
		"credits":
			leaf = _leaf(target)
			var cv := credits_view()
			cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
			leaf.body.add_child(cv)
			leaf.add_footer_spacer()
			leaf.add_close()
		"stats":
			var sd := StatsDialog.make()
			sd.leaf.set_eyebrow("")   # it was Decks > Statistics; now a cog section (owner M5)
			return sd
		_:
			return null
	return leaf


## The Customisation panel fits its rows (the design's 860 px holds seven tables in two rows): the
## panel keeps its top and shrinks to the rows it has.
static func _fit_customisation(leaf: MenuLeaf, cp: CustomisationPanel) -> void:
	var rows := ceili(Customisation.TABLES.size() / float(CustomisationPanel.PER_ROW))
	var spare := (2 - rows) * (CustomisationPanel.THUMB_H + 8.0 + 18.0 + 8.0 + 16.0 + 14.0)
	if spare > 0.0:
		var r: Rect2 = LEAF_RECTS["customisation"]
		r.size.y -= spare + 30.0
		r.position.y = roundf(500.0 - r.size.y / 2.0)
		leaf.set_rect(r)


## A labelled field of a content panel: the italic gold label over its control.
static func _field(label: String, ctl: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Field_" + label.replace(" ", "")
	v.add_theme_constant_override("separation", 8)
	v.add_child(Gilt.eyebrow(label.to_upper(), 13, Gilt.GOLD, 4.0))
	v.add_child(ctl)
	return v


## The Best of and Decks pickers shared by every "start a series" panel (host-game.png): one segment
## per series length (SessionOptions.BEST_OF_CHOICES, numbers only) and the two deck mode tiles.
func _series_rows(v: VBoxContainer) -> void:
	var opts := _options.series
	# J26 (owner, 22 Oct): the draft composition is fixed; a stale count from before J26 is dropped.
	opts.erase("draft_quota")
	var labels: Array = []
	for n in SessionOptions.BEST_OF_CHOICES:
		labels.append(str(n))
	var bo := GiltSegments.new(labels, maxi(0, SessionOptions.BEST_OF_CHOICES.find(int(opts["best_of"]))))
	bo.name = "SeriesLength"
	for b in bo.buttons:
		b.font_size = 17
		b.track = 1.0
		b.pad_x = 10.0
	bo.chosen.connect(func(i):
		opts["best_of"] = SessionOptions.BEST_OF_CHOICES[i]
		series_options_changed.emit())
	v.add_child(_field("Best of", bo))
	_rows_best_of = bo
	var dm := DeckModePicker.new(0 if String(opts["deck_mode"]) == "starter" else 1)
	_rows_decks = dm
	dm.chosen.connect(func(i):
		opts["deck_mode"] = "starter" if i == 0 else "draft"
		series_options_changed.emit())
	v.add_child(_field("Decks", dm))


## Two seat cards with "VS" between them (host-game.png's lobby preview).
static func _seats(a: GiltSeat, b: GiltSeat) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = "Seats"
	h.add_theme_constant_override("separation", 16)
	h.add_child(a)
	var vs := Gilt.heading("VS", 16, Gilt.GOLD, 3.0, false)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(vs)
	h.add_child(b)
	return h


## The local player's seat: name, "Host · Rank IV" (placeholder rank) and the round avatar.
static func _you_seat(role: String = "") -> GiltSeat:
	var sub := PlayerProfile.RANK_SHORT if role == "" else "%s  ·  %s" % [role, PlayerProfile.RANK_SHORT]
	var s := GiltSeat.new(PlayerProfile.display_name(), sub, PlayerProfile.avatar())
	s.name = "YouSeat"
	return s


## A Gilt check box with the toggle latch sound.
static func _check(text: String, on: bool, toggled: Callable) -> GiltCheck:
	var cb := GiltCheck.new(text, on)
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SettingsForm.toggle_sound(cb)
	cb.toggled.connect(toggled)
	return cb


## The footer's primary start banner (300 x 57) running `fn`, after a Cancel when `cancel` (the page
## panels have none: their close button is enough, owner M7).
func _footer_start(leaf: MenuLeaf, text: String, fn: Callable, cancel: bool = true) -> GiltButton:
	leaf.add_footer_spacer()
	if cancel:
		leaf.add_close("Cancel")
	var b := GiltButton.new(text, "primary")
	b.name = "Start"
	b.custom_minimum_size = START_SIZE
	b.set_meta(Sfx.FAMILY_META, "primary")
	b.pressed.connect(func():
		if not b.disabled:   # a disabled button's pressed may still be emitted from code
			fn.call())
	leaf.footer.add_child(b)
	return b


## J24: the "Choose the bot's deck" toggle of Versus Bot, shown while Custom decks is chosen (a draft
## has no deck to choose) and remembered for this viewer (SessionOptions).
func _bot_deck_box(leaf: MenuLeaf) -> GiltCheck:
	var cb := _check("Choose the bot's deck", _options.choose_bot_deck, func(on: bool): _options.set_choose_bot_deck(on))
	cb.name = "ChooseBotDeck"
	var sync := func():
		if is_instance_valid(cb):
			cb.visible = String(_options.series.get("deck_mode", "starter")) == "starter"
	series_options_changed.connect(sync)
	cb.tree_exiting.connect(func(): if series_options_changed.is_connected(sync): series_options_changed.disconnect(sync))
	sync.call()
	leaf.footer.add_child(cb)
	return cb


## This computer's address on the local network (the first private IPv4), or "127.0.0.1".
static func local_address() -> String:
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.begins_with("192.168.") or s.begins_with("10."):
			return s
		if s.begins_with("172."):
			var second := int(s.get_slice(".", 1))
			if second >= 16 and second <= 31:
				return s
	return "127.0.0.1"


# ---------------------------------------------------------------- credits

## Opens a credits link (tests swap it out so no browser opens).
static var link_opener: Callable = default_link_opener


## Opens web address `url` in the player's browser.
static func default_link_opener(url: String) -> void:
	OS.shell_open(url)


## Third-party asset credits and licences from data/credits.json in a ScrollArea (24 px fade masks
## while more lies above or below): each section under a Gilt section label, its paragraphs in EB
## Garamond with 4 px between them.
static func credits_view() -> Control:
	var sa := ScrollArea.new()
	sa.name = "Credits"
	sa.custom_minimum_size = Vector2(0, 200)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	sa.set_content(v)
	var data = JSON.parse_string(FileAccess.get_file_as_string(CREDITS_PATH))
	var first := true
	for sec in (data.get("sections", []) if data is Dictionary else []):
		if not first:
			var g := Control.new()
			g.custom_minimum_size = Vector2(0, CREDITS_HEAD_GAP - 6)
			v.add_child(g)
		first = false
		var h := GiltSection.new(String(sec.get("title", "")))
		h.name = "Section"
		v.add_child(h)
		for line in sec.get("lines", []):
			v.add_child(credit_line(String(line)))
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(0, 24)   # the last line can scroll clear of the bottom fade
	v.add_child(tail)
	return sa


## Final review #12: one credits paragraph at a comfortable reading size (CREDITS_PX). Its
## [url=https://...]label[/url] links show their short label in pale gold, the address as the tooltip
## while hovered, and open it on a click (link_opener) with the select cue. A raw address is never
## printed, so nothing wraps mid-path.
static func credit_line(line: String) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.set_meta("credit_line", true)
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_override("normal_font", Gilt.body_font())
	rt.add_theme_font_override("bold_font", Gilt.body_font(600))
	rt.add_theme_font_size_override("normal_font_size", CREDITS_PX)
	rt.add_theme_font_size_override("bold_font_size", CREDITS_PX)
	rt.add_theme_color_override("default_color", CREDITS_COLOR)
	rt.add_theme_constant_override("line_separation", CREDITS_LEADING)
	var gold := Gilt.GOLD_L.to_html(false)
	var link := RegEx.create_from_string("\\[url=([^\\]]+)\\](.*?)\\[/url\\]")
	rt.text = link.sub(line, "[url=$1][color=#%s]$2[/color][/url]" % gold, true)
	rt.meta_hover_started.connect(func(meta: Variant) -> void:
		rt.tooltip_text = String(meta)
		rt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
	rt.meta_hover_ended.connect(func(_meta: Variant) -> void:
		rt.tooltip_text = ""
		rt.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	rt.meta_clicked.connect(func(meta: Variant) -> void:
		var url := String(meta)
		if url.begins_with("https://"):
			Sfx.play("select")
			link_opener.call(url))
	return rt
