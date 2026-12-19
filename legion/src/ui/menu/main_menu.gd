class_name MainMenu
extends Control
## The main menu (Gilt redesign, owner 5 Dec 2026, and the owner's feedback of 6 Dec 2026: M1-M9,
## designs main-menu.png, play.png, online.png, host-game.png, join-game.png). Two kinds of view over
## the menu painting (GiltBackdrop "menu"):
##
## - The top level: the top bar (the round avatar, the player's name and placeholder rank on the left;
##   the placeholder coins and the cog on the right, owner MM1), the LEGION title block with "RISE OF
##   THE ORDER" under it and a symmetrical rule (MM3), the items Continue (only while a series or a
##   campaign run is saved: it resumes the newest; owner, 9 Dec 2026: an item like Play, no longer a
##   banner), Play, Collection, Settings and Quit (no sub lines; MM4 larger, MM6 Collection), the identity foot, and on the right three fanned cards (they splay on hover, MM5)
##   and, while a game can be continued, the saved game box (owner, 10 Dec 2026 (b), #52-#54: the most recently
##   played series, campaign run or multiplayer series; clicking it opens Saved games, the list of them all). Its
##   sections open centred over the dimmed menu (#21: centred on the screen). The front page (owner, 18 Dec 2026, #1:
##   with Settings and Quit, which are in its list too) and every page have the gem count and the menu button
##   (#38: the burger) at the top right (MM2): a section chosen there opens
##   over the page. Clicking the profile (avatar and name) opens the profile chooser (owner, 9 Dec 2026,
##   batch 4: ProfileMenu: Profile, Customisation, Statistics), whose rows open the profile dialog (the
##   player's name and icon, ProfileDialog), the Customisation panel and the Statistics panel, each centred
##   over the dimmed menu like the cog's sections.
## - A page (MenuPage): Play (banners Tutorial, Single player, Multiplayer), Single player (Campaign, Versus
##   Bot), Multiplayer (Host Game, Join Game), Campaign (the new-campaign panel and its Options dialog),
##   Host Game and Versus Bot (the series set-up panel), Join Game (the friends list) and Tutorial (the
##   lessons). Each has the small wordmark, a crumb to the page above and the page title.
##
## Host LAN and Join LAN are not offered and `_leaf_panel` builds nothing for them while NetSession.lan_enabled is
## false (owner, 10 Dec 2026; hot-seat is gone for good). Edits the shared SessionOptions; everything that leaves the
## menu is a signal handled by Main.
##
## Esc (Main forwards it to step_back) closes the cog menu or the shown panel, else goes up one page.

## Emitted when a game against the bot is chosen.
signal bot_requested
## Campaign (owner, 8 Dec 2026): a new run from seed code `code` ("" = a random seed).
signal campaign_new_requested(code: String)
## Campaign: resume the saved run.
signal campaign_resume_requested
## Emitted to host a LAN game on a port (only while NetSession.lan_enabled).
signal lan_host_requested(port: int)
## Emitted to join a LAN game (only while NetSession.lan_enabled).
signal lan_join_requested(host: String, port: int)
## Emitted to start the lobby's series (Start series; enabled once a guest has joined and is ready).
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
## Emitted once a saved series has been abandoned from Saved games (its save deleted, after the question).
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
## Emitted to open the game history page (the profile chooser's History, owner 10 Dec 2026 b, #13).
signal history_requested
## Emitted when the gem count at the top right is clicked (owner, 10 Dec 2026, batch b, #35: the gem shop).
signal gem_shop_requested

## The top level's items [label, target] (owner M2-M4: no Options, Decks and Collection merged into
## Decks). "resume" is Continue, shown only while a game can be continued (SavedGames); #53: it reads "Continue
## series" or "Continue campaign" while there is one, "Continue" (opening Saved games) while there are several.
## Owner MM6 (7 Dec 2026): the Decks item reads "Collection" (it still opens the deck list, whose tabs are
## the cards and the decks). Owner (9 Dec 2026): Continue is an item like Play, just above it.
## Owner, 18 Dec 2026, #1: "add the menu burger icon to the main screen top right, with settings/quit options": Settings
## and Quit are in the burger's menu and, as since 14 Dec (#11), in this list (owner, 19 Dec 2026: "it should show those
## options in the main menu burger icon and the main menu list").
const ROOT_ITEMS := [["Continue", "resume"], ["Play", "@play"], ["Collection", "decks"], ["Settings", "settings"],
	["Quit", "quit"]]
## The cog's dropdown (owner M5): [label, target, icon] (MenuCog's, shared with every menu screen's cog).
## Owner (8 Dec 2026): the main menu's cog also offers Quit.
## Owner, 9 Dec 2026, batch 4: Customisation and Statistics left the cog for the profile chooser (ProfileMenu).
## Owner, 10 Dec 2026 (b), #37: Quit on the top level too; its icon is the other menus' Quit (the in-game menu's and
## the campaign map's). Owner, 11 Dec 2026, #4: every menu screen's menu has it, as "Quit to desktop" (MenuCog.MENU_ITEMS).
## Owner, 11 Dec 2026, group N: Main menu in Credits' place (left out on the front page, cog_items); Credits opens from
## the foot of Settings.
const COG_ITEMS := MenuCog.MENU_ITEMS
## The sections shown centred over the dimmed top level: the cog's and the profile chooser's (batch 4), and the
## saved series list (design review N2: a modal like the others, not a panel pinned over the card fan).
const CENTRED_SECTIONS := ["settings", "credits", "customisation", "stats", "saves"]
## The pages: name -> [title, the page the crumb returns to ("" = the top level)].
const PAGES := {
	"play": ["Play", ""], "online": ["Multiplayer", "play"], "host": ["Host Game", "online"],
	"join": ["Join Game", "online"], "bot": ["Versus Bot", "solo"], "tutorial": ["Tutorial", "play"],
	# Owner (8 Dec 2026): the Play page's middle banner is Solo, which holds Versus Bot and the Campaign.
	# Owner (9 Dec 2026): the pages are titled as their banners are ("Single player", "Multiplayer").
	"solo": ["Single player", "play"], "campaign": ["Campaign", "solo"],
}
## Top-level item offered first to a profile that has not played yet (F04-09); opens lesson 1.
const PLAY_TUTORIAL_ITEM := ["Tutorial", "play_tutorial"]   # P batch (owner, 18 Nov): one word

## Layout of the top level (main-menu.png, 1600 x 1000; the tagline now sits under the wordmark).
const TITLE_POS := Vector2(120, 186)
const LOGO_PX := 112
const TAGLINE_PX := 21
## The rule under the tagline spans the wordmark (MM3: symmetrical, centred under it).
const RULE_W := 0.0
const MENU_POS := Vector2(120, 400)
const MENU_W := 440.0
const MENU_GAP := 6
## Owner MM4 (7 Dec 2026): larger item labels (were 22 px).
const ITEM_PX := 30
const FOOT_POS := Vector2(120, 948)
## The identity foot's text ("Logged in as ... · v0.8.10"; owner B12, 7 Dec 2026: a bit bigger, was 13).
const IDENTITY_PX := 15
const STATUS_POS := Vector2(120, 918)
## #36 (owner, 10 Dec 2026 (b)): the build version at the bottom right, its right edge at the top bar's right inset
## (the menu button's edge), on the identity foot's last line.
const VERSION_RIGHT := 48.0
## The top bar's tooltips (#17).
const PROFILE_TIP := "Profile"
const PAGE_STATUS_POS := Vector2(56, 900)
const SERIES_POS := Vector2(850, 740)

## The banners of the Play and Online pages (play.png, online.png): the card whose art each shows,
## its icon, eyebrow, description and tint. Art by card id (assets/art/cards/<id>.webp).
## Owner (9 Dec 2026): Solo / Single player and Online / Multiplayer (no "Steam").
## Owner, 9 Dec 2026, batch 4: the pennants' art is these cards' (by name in data/cards.json; BANNER_CARDS,
## the test pins the ids to the names), drawn from the top of the art (GiltBanner.art_focus), and the
## eyebrow over Versus Bot reads "Practice".
## Owner, 10 Dec 2026: no footer line at the bottom of any pennant, and the line under each image is the owner's.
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
## Batch 4: the card named for each pennant (the owner's list; BANNERS' "art" ids are these cards').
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

## Content panel rects (the designs'); every cog section is OPTIONS_PANEL_W wide.
const LEAF_RECTS := {
	"settings": Rect2(620, 160, 920, 680), "credits": Rect2(620, 160, 920, 680),
	"customisation": Rect2(620, 70, 920, 860), "stats": Rect2(620, 150, 920, 700),
	"host_online": Rect2(410, 192, 780, 647), "bot": Rect2(410, 192, 780, 647),
	"host_lan": Rect2(700, 150, 780, 700), "tutorial": Rect2(410, 192, 780, 675), "join_lan": Rect2(700, 300, 780, 400),
	# Owner (9 Dec 2026): the new-campaign panel is small (its height fits its content).
	"campaign": Rect2(520, 330, 560, 200), "campaign_saved": Rect2(500, 330, 600, 220),
	# Saved games: 780 wide, its height fits its rows (at most 700), centred on the screen (#21).
	"saves": Rect2(690, 150, 780, 700),
}
const OPTIONS_PANEL_W := 920.0
const OPTIONS_LEAVES := ["settings", "customisation", "credits"]
## Each panel's eyebrow: [section, context]. Owner, 9 Dec 2026, batch 4 (design review m7): one head pattern for
## every menu modal and panel, the title alone (no kicker): the title already says what the panel is. Only the
## switched-off LAN panels keep theirs.
const LEAF_TAGS := {
	"host_lan": ["Play", "LAN"], "join_lan": ["Play", "LAN"],
	"saves": ["", ""], "settings": ["", ""], "customisation": ["", ""], "credits": ["", ""],
	"host_online": ["", ""], "bot": ["", ""], "tutorial": ["", ""], "campaign": ["", ""],
}
## Batch 4 (design review M8): a page's panel is titled by what it does, never by the page's own title above it
## (Versus Bot > "New series", Host Game > "Lobby", Tutorial > "Lessons", Campaign > "New campaign").
const LEAF_TITLES := {
	"bot": "New series", "host_lan": "Host LAN", "join_lan": "Join LAN",
	"host_online": "Lobby", "tutorial": "Lessons", "saves": "Saved games", "settings": "Settings",
	"customisation": "Customisation", "credits": "Credits", "campaign": "New campaign",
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
## The host's start button on the Host Game screen (owner HG2, 7 Dec 2026; was "Host lobby").
## Batch 4 (design review N3): as Versus Bot's. Owner, 10 Dec 2026, batch b (#28): "the pre-game lobby for
## multiplayer/verse bot should say start duel not battle".
const HOST_START_TEXT := "Start duel"
## Versus Bot's start button (#28, as the lobby's).
const BOT_START_TEXT := "Start duel"
## The no-gems warning under "Choose the bot's deck" (owner, 10 Dec 2026, batch b, #19): its icon and colour.
const NO_GEMS_ICON := "triangle-alert"
const NO_GEMS_COLOR := Color("f09a6a")
## #53 (owner, 10 Dec 2026 (b)): the lobby of a saved multiplayer series starts it again with this.
const RESUME_START_TEXT := "Resume series"
## #53: a friend who joins the lobby of a saved series that is not theirs watches (the series is that friend's
## opponent's); the foot says why (%s: the saved opponent).
const RESUME_SPECTATOR_TEXT := "This lobby resumes a saved series with %s. You can watch."
## #53: starting a new series while one of its kind is saved replaces it (one series, one campaign, one multiplayer
## series at a time): asked first.
const REPLACE_TITLE := "Replace saved series?"
## #53: the saved opponent's seat in the resume lobby (a click invites), and the score's size between the seats.
const RESUME_INVITE := "Invite"
const RESUME_SCORE_PX := 26
## The lobby's Decks field: each player's own choice (owner, 10 Dec 2026).
const LOBBY_DECKS_LABEL := "Your deck"
## Page panels drawn without the rule under their title (owner HG1, 7 Dec 2026: the Host Game modal; the
## Versus Bot and Lessons panels share its look).
const RULELESS_LEAVES := ["host_online", "bot", "tutorial", "campaign"]
## The campaign panel's title while a run is saved, and the question before abandoning it (owner, 9 Dec
## 2026: always "Abandon campaign", never "Abandon run").
const CAMPAIGN_SAVED_TITLE := "Current campaign"
const ABANDON_TITLE := "Abandon campaign?"
## Saved games' question before a saved series is dropped (owner, 11 Dec 2026, #15: "it shouldn't say delete series in
## that modal it should say abandon"), and the confirm and row buttons' word for both kinds.
const ABANDON_SERIES_TITLE := "Abandon series?"
const ABANDON_WORD := "Abandon"
## Primary start buttons (host-game.png "Host Lobby").
const START_SIZE := Vector2(300, 57)
## Batch 4 (design review m14, round 2): a secondary + primary pair (Options / Start run, Abandon / Continue) sits
## this far right of its node-bound centre, so the pair's visible extents (the box's left edge to the end of the
## primary's text and bright hairlines, which stop short of its node) centre on the panel (measured: 10 px left it
## 8 px short).
const PAIR_NUDGE := 18.0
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
## The Host Game screen's lobby (owner, 6 Dec 2026): "host" (this player hosts) or "guest" (this player
## joined a friend's lobby: the host's settings read-only, Ready up), the seats (left: the host; right:
## the open seat / the guest), the footer button (Start series / Ready up) and the last state set_lobby got.
var lobby_role := "host"
## Set while a page is built for the series result's Try again (owner, 14 Dec 2026, #18): the Versus Bot page and the
## lobby keep the series' deck or draft choice instead of opening with none chosen (#18 of 10 Dec), so the player is back
## with the same setup.
var keep_choices := false
var lobby_host_seat: GiltSeat
var lobby_seat: GiltSeat
var lobby_button: GiltButton
var lobby_state: Dictionary = {}
## #53: the saved multiplayer series (a SeriesStore.list() entry) the Host Game screen resumes, else {}.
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
var _scrim_tw: Tween
## The Best of and Decks pickers of the last series panel built (the lobby locks them for a guest).
var _rows_best_of: GiltSegments
var _rows_decks: DeckModePicker
## The open dialog over the menu (the profile chooser, the profile, the campaign's Options), else null.
var _dialog: GiltModal
## Campaign (owner, 9 Dec 2026): the seed code of the next new run, set in the Options dialog ("" = random).
## Batch 4: the seed is shown in the Options dialog only, never on the campaign panels.
var campaign_seed := ""
## The shown campaign panel.
var _campaign_leaf: MenuLeaf
## The open "Abandon campaign?" (or "Abandon series?") confirmation, else null.
var _abandon_confirm: ConfirmDialog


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
	_root_view.resized.connect(_seat_showcase)
	_seat_showcase()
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
	var last := (foot.get_child(foot.get_child_count() - 1) as Control).get_combined_minimum_size().y
	foot.position = FOOT_POS - Vector2(0, foot.get_combined_minimum_size().y - last)
	_root_view.add_child(foot)
	_root_view.add_child(MainMenu.version_label(FOOT_POS.y))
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


## Owner, 18 Dec 2026 (#17): in a window wider than the design the card fan and the saved game move over by half the
## extra width, between the menu and the right edge (they stayed put and left the right side empty).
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


## The top bar (owner MM1, 7 Dec 2026): the player's round avatar with their name over the placeholder
## rank on the left; the placeholder coins and the cog on the right, as on every menu screen's bar (MM2).
## The cog opens the cog menu (owner M5) through this menu's content area.
func _top_bar() -> GiltTopBar:
	var tb := GiltTopBar.new("", "", true)
	tb.back_button.visible = false
	MainMenu.shop_link(tb.right_box, gem_shop_requested.emit)
	cog = tb.cog
	cog.handler = func(): toggle_cog_menu(cog)
	tb.left_box.add_child(_profile_button())
	return tb


## Makes the gem count under `holder` (GiltTopBar.GemCount "Gems") open the gem shop: `fn` runs on its click (owner,
## 10 Dec 2026, batch b, #35: "Clicking on gems in the top right of the main menu should allow buying gems"). It is the
## count's `handler`: the main menu opens the shop as a screen of its own (other bars open it over themselves, #1).
static func shop_link(holder: Node, fn: Callable) -> void:
	var g := holder.find_child("Gems", true, false) as GiltTopBar.GemCount
	if g == null:
		return
	g.clickable = true
	g.handler = fn


## The top bar's profile block as a button (owner, 9 Dec 2026): hovered or focused, the name and the
## avatar's ring light in pale gold; a click (or Enter) opens the profile chooser (batch 4).
func _profile_button() -> HBoxContainer:
	var prof := MainMenu.profile_block()
	prof.mouse_filter = Control.MOUSE_FILTER_STOP
	prof.focus_mode = Control.FOCUS_ALL
	prof.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	prof.tooltip_text = PROFILE_TIP   # #17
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


## Opens the profile chooser (owner, 9 Dec 2026, batch 4) over the dimmed menu: Profile, Customisation,
## Statistics. A row closes it and opens its panel (profile_choice); Esc or the scrim close it.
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
		history_requested.emit()   # owner, 10 Dec 2026 (b), #13: the game history page (Main shows it)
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
	return _dialog != null and is_instance_valid(_dialog) and not _dialog._closing


## The player's profile of the main menu's top bar: the round avatar, then the name over the
## placeholder rank, left aligned.
static func profile_block() -> HBoxContainer:
	var prof := HBoxContainer.new()
	prof.name = "Profile"
	prof.add_theme_constant_override("separation", 14)
	prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var av := GiltAvatar.new(PlayerProfile.avatar(), 44.0)
	av.name = "Avatar"
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prof.add_child(av)
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", 2)
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Gilt.heading(PlayerProfile.display_name(), 16, Gilt.IVORY, 1.0, false)
	nm.name = "PlayerName"
	txt.add_child(nm)
	var rk := Gilt.eyebrow(PlayerProfile.RANK_TEXT, 13, Gilt.GOLD, 1.5)
	rk.name = "Rank"
	txt.add_child(rk)
	txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prof.add_child(txt)
	prof.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return prof


## The identity foot of the top level and of every page: with Steam up, who is logged in ("Logged in as Fergus");
## without Steam, why it is off (F1, owner feedback 20 Oct). The persona is read live, never stored. The build
## version is no longer part of it (#36, owner 10 Dec 2026 (b): version_label, at the bottom right).
static func identity_block() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "IdentityBlock"
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if SteamBridge.available():
		var who := Gilt.eyebrow("Logged in as %s" % SteamBridge.persona(), IDENTITY_PX, Gilt.DIM, 2.0)
		who.name = "LoggedIn"
		box.add_child(who)
		return box
	var msg := Gilt.eyebrow(SteamBridge.describe(), IDENTITY_PX, Gilt.DIM, 1.0)
	msg.name = "SteamState"
	box.add_child(msg)
	return box


## The build version ("v0.8.18") at the bottom right of the main menu and its pages (#36): its right edge
## VERSION_RIGHT in from the screen's right edge, on the identity foot's last line (`foot_y`: that line's top, as the
## foot is placed: from the top of the screen).
static func version_label(foot_y: float) -> Label:
	var v := Gilt.eyebrow("v%s" % SteamBridge.build_version(), IDENTITY_PX, Gilt.DIM, 2.0)
	v.name = "BuildVersion"
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.anchor_left = 1.0
	v.anchor_right = 1.0
	v.anchor_top = 0.0
	v.anchor_bottom = 0.0
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.offset_right = -VERSION_RIGHT
	v.offset_left = -VERSION_RIGHT - 240.0
	v.offset_top = foot_y
	v.offset_bottom = foot_y + v.get_combined_minimum_size().y
	return v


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
		# #52, #54: the most recently played game, the others stacked behind it; a click lists them all.
		series_panel = MenuSeriesPanel.new(games[0], games.size())
		series_panel.position = SERIES_POS
		series_panel.pressed.connect(func(): pick("saves"))
		_showcase.add_child(series_panel)
	_showcase.visible = showcase_shown()


## The top level's items for `games` (SavedGames.entries()): Tutorial first for a profile that has not played
## (F04-09), then Continue while a game can be continued (just above Play; #53: "Continue series" / "Continue
## campaign" for one game, "Continue" for several), Play, Collection, Settings and Quit.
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


## "Single game" / "Best of 3".
static func best_of_text(n: int) -> String:
	return "Single game" if n <= 1 else "Best of %d" % n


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


# ---------------------------------------------------------------- the cog menu (owner M5)

## Opens the cog's dropdown under `from` (the top bar's cog, or a page's; the top bar's when null), or
## closes it when open. The cog it hangs from stays lit while it is open (owner O30).
func toggle_cog_menu(from: Control = null) -> void:
	if cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open():
		cog_menu.close()
		return
	var anchor: Control = from if from != null else (page_view.cog if page_view != null else cog)
	cog_menu = GiltDropdown.new(cog_items())
	cog_menu.name = "CogMenu"
	MenuCog.widen(cog_menu)   # #4 (11 Dec 2026): room for "Quit to desktop"
	cog_menu.chosen.connect(pick)
	var r := anchor.get_global_rect() if anchor.is_inside_tree() else Rect2(1520, 22, 28, 28)
	cog_menu.open_at(self, r, anchor)


## The cog's rows here: COG_ITEMS on a page; on the front page without Main menu (owner, 11 Dec 2026, group N: the
## player is already there).
func cog_items() -> Array:
	if page != "":
		return COG_ITEMS
	return COG_ITEMS.filter(func(it): return String(it[1]) != String(MenuCog.MAIN_MENU_ITEM[1]))


## True while the cog's dropdown is open.
func cog_menu_open() -> bool:
	return cog_menu != null and is_instance_valid(cog_menu) and cog_menu.is_open()


## Opens Settings at the top level (the cog menu's first item).
func open_settings() -> void:
	pick("settings")


# ---------------------------------------------------------------- navigation

## Chooses menu target `target`: "@<page>" opens a page, "resume" continues the one game that can be continued (or,
## with several, lists them: Saved games, #53),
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
			# Owner, 11 Dec 2026 (#28, "yes you should always ask to quit"): the main menu's Quit and its menu's Quit to
			# desktop ask first, as every other quit does (Main.quit_to_desktop).
			var scene := get_tree().current_scene
			if scene != null and scene.has_method("quit_to_desktop"):
				scene.call("quit_to_desktop")
			else:
				get_tree().quit()
		"main_menu":
			# Group N (11 Dec 2026): the cog's Main menu, from a page straight to the front page.
			if page != "":
				open_page("")
		"decks":
			decks_requested.emit()
		"builder":
			deck_builder_requested.emit()
		"cards":
			card_list_requested.emit()
		"play_tutorial":
			tutorial_requested.emit(0)
		"resume":
			# #53 (owner, 10 Dec 2026 (b)): one game goes straight back to it; several open Saved games.
			var games := SavedGames.entries()
			if games.size() == 1:
				var g: Dictionary = games[0]
				resume_game(String(g.get("id", "")), String(g.get("mode", SavedSeriesList.CAMPAIGN_MODE)))
			elif games.size() > 1:
				pick("saves")
		"invite":
			steam_invite_requested.emit()
		"host_online":
			open_page("host")
		"join_online":
			open_page("join")
		"bot", "tutorial", "solo", "campaign":
			open_page(target)
		_:
			var panel := _leaf_panel(target)
			if panel == null:
				return
			# MM2: a cog section opens over the page it was chosen on (the page, and an open lobby, stay).
			if page != "" and not is_cog_section(target):
				_leave_page()
			_menu_leaf = target
			_mark_active()
			_set_center(panel, is_cog_section(target))


## Continues saved game `id` played in mode `mode` (#53): the campaign run (mode SavedSeriesList.CAMPAIGN_MODE), a
## multiplayer series hosted over Steam (its lobby, open_resume_lobby) or any other series (Main reopens it the way
## it was played: resume_requested).
func resume_game(id: String, mode: String) -> void:
	if mode == SavedSeriesList.CAMPAIGN_MODE:
		campaign_resume_requested.emit()
	elif mode == "steam":
		open_resume_lobby(id)
	else:
		resume_requested.emit(id, mode)


## Abandons saved game `id` (mode `mode`) from Saved games, after asking: a series "Abandon series?" (#15, owner 11 Dec
## 2026: the word is Abandon, never Delete), the campaign run "Abandon campaign?" (its gems so far are still paid).
func delete_game(id: String, mode: String) -> void:
	if mode == SavedSeriesList.CAMPAIGN_MODE:
		confirm_abandon_campaign()
	else:
		confirm_abandon_series(id)


## Asks "Abandon series?" for saved series `id` (the shared ConfirmDialog, as the campaign's; the cancel holds the
## focus); Abandon runs abandon_series.
func confirm_abandon_series(id: String) -> ConfirmDialog:
	if _abandon_confirm != null and is_instance_valid(_abandon_confirm):
		_abandon_confirm.close(false)
	_abandon_confirm = ConfirmDialog.open(self, ABANDON_SERIES_TITLE, "", ABANDON_WORD, abandon_series.bind(id), "Cancel",
		"Series", "danger")
	return _abandon_confirm


## Abandons saved series `id`: deletes its save, rebuilds the top level (Continue follows the saves) and keeps Saved
## games open without it (closed when nothing is left), as abandoning the campaign run there does; then tells Main
## (delete_save_requested).
func abandon_series(id: String) -> void:
	SeriesStore.delete(id)
	_build_root()
	if _menu_leaf == "saves":
		if SavedGames.entries().is_empty():
			step_back()
		else:
			_set_center(_leaf_panel("saves"), true)
	delete_save_requested.emit(id)


## #53 (owner, 10 Dec 2026 (b)): resuming the multiplayer series saved as `id` opens its lobby (the Host Game screen as
## the host): Best of and the decks show the saved series and are locked, the opponent's seat names the saved
## opponent, the score stands between the seats; only inviting is open. Main opens the lobby with the saved series
## (lobby_opened, lobby_resume_id); once the saved opponent has joined and is ready, Resume series carries on.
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


## True while the shown lobby resumes a saved multiplayer series (#53).
func lobby_resuming() -> bool:
	return page == "host" and not lobby_resume.is_empty()


## The id of the saved series the shown lobby resumes ("" for a new series).
func lobby_resume_id() -> String:
	return String(lobby_resume.get("id", "")) if lobby_resuming() else ""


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
	lobby_resume = {}
	lobby_host_seat = null
	lobby_seat = null
	lobby_button = null
	lobby_closed.emit(role)


## Shows lobby state `state` (NetSession.lobby_state(), plus "steam": false when Steam is off) on the
## Host Game screen. Host: the open seat becomes the guest (name, avatar, the ready tick) and Start series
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
			lobby_host_seat.set_player(hn if hn != "" else "Host", "Host  ·  %s" % PlayerProfile.RANK_SHORT, PlayerProfile.seat_avatar(String(state.get("host_icon", "")), state.get("host_avatar")), "user")
		else:
			lobby_host_seat.set_player(hn if hn != "" else "Host", "Connecting…", PlayerProfile.seat_avatar(String(state.get("host_icon", "")), state.get("host_avatar")), "loader", true)
		if bool(state.get("spectator", false)):
			var gn := String(state.get("guest_name", ""))
			# #53: a saved series' seat names its saved opponent while they are away.
			var seat_name := gn if bool(state.get("guest_joined", false)) or (bool(state.get("resume", false)) and gn != "") else "Open Seat"
			lobby_seat.set_player(seat_name, "", null, "user", not bool(state.get("guest_joined", false)))
		lobby_seat.ready_mark = connected and ready_now
		lock_series_rows(int(state.get("best_of", 0)), connected)
		# #53: a saved series' lobby: the guest's deck is the save's, locked; the score stands between the seats.
		var resuming := bool(state.get("resume", false)) and connected
		if resuming and _rows_decks != null and is_instance_valid(_rows_decks):
			var gm: Array = state.get("deck_modes", [])
			_rows_decks.select(DeckModePicker.index_of(str(gm[1]) if gm.size() == 2 else ""))
		_set_lobby_score(state.get("scores", []) if resuming else [])
		if resuming and bool(state.get("spectator", false)):
			status_label.text = RESUME_SPECTATOR_TEXT % String(state.get("guest_name", ""))
		# Owner, 10 Dec 2026: Decks is the guest's own choice, live until they ready up.
		_lock_deck_picker(resuming or not connected or ready_now or bool(state.get("spectator", false)))
		_sync_seat_decks()
		lobby_button.text = "Unready" if ready_now else "Ready up"
		# #18: Ready up waits for the guest's own deck or draft (#53: a saved series has it already).
		var chosen := resuming or String(_options.series.get("deck_mode", "")) in Series.DECK_MODES
		lobby_button.disabled = not connected or bool(state.get("spectator", false)) or not (chosen or ready_now)
		return
	var steam := bool(state.get("steam", true))
	# The lobby keeps the host's choice when this screen is built again (a start that failed): the picker shows it.
	var held := str((state.get("deck_modes", []) as Array)[0]) if (state.get("deck_modes", []) as Array).size() == 2 else ""
	if held in Series.DECK_MODES and not (String(_options.series.get("deck_mode", "")) in Series.DECK_MODES):
		_options.series["deck_mode"] = held
		if _rows_decks != null and is_instance_valid(_rows_decks):
			_rows_decks.select(DeckModePicker.index_of(held))
	if bool(state.get("guest_joined", false)):
		var gname := String(state.get("guest_name", ""))
		lobby_seat.set_player(gname if gname != "" else "Guest", "Guest  ·  %s" % PlayerProfile.RANK_SHORT, PlayerProfile.seat_avatar(String(state.get("guest_icon", "")), state.get("guest_avatar")), "user")
		lobby_seat.clickable = false
	elif lobby_resuming():
		lobby_seat.set_player(_resume_opponent(), RESUME_INVITE, null, "user-plus", true)   # #53: the saved opponent
		lobby_seat.clickable = steam
	else:
		lobby_seat.set_player("Open Seat", "Invite a friend", null, "user-plus", true)
		lobby_seat.clickable = steam
	lobby_seat.ready_mark = bool(state.get("guest_joined", false)) and ready_now
	lobby_seat.modulate.a = 1.0 if steam else 0.42   # GiltButton's disabled fade
	_sync_seat_decks()
	lobby_button.disabled = not (steam and bool(state.get("can_start", false)))


## Guest: shows the host's Best of `best_of` and locks it (the host's choice stays lit, the other options fade;
## nothing takes clicks). Before the host's lobby arrives (`known` false) every option fades. Decks is the
## guest's own (owner, 10 Dec 2026; _lock_deck_picker).
func lock_series_rows(best_of: int, known: bool) -> void:
	if _rows_best_of == null or not is_instance_valid(_rows_best_of):
		return
	var bi := SessionOptions.BEST_OF_CHOICES.find(best_of)
	if bi >= 0:
		_rows_best_of.select(bi)
	for i in _rows_best_of.buttons.size():
		var b := _rows_best_of.buttons[i]
		b.disabled = not known or i != _rows_best_of.selected
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE


## Guest: locks the Decks picker (`locked`: before the host's lobby arrives, while ready, a spectator; the chosen
## tile stays lit, the other fades) or frees it for the guest's own choice.
func _lock_deck_picker(locked: bool) -> void:
	if _rows_decks == null or not is_instance_valid(_rows_decks):
		return
	for i in _rows_decks.buttons.size():
		var t := _rows_decks.buttons[i]
		t.disabled = locked
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
		t.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
		t.chosen = i == _rows_decks.selected
		t.modulate.a = 1.0 if (t.chosen or not locked) else 0.42


## The lobby seats' deck pictures (owner, 10 Dec 2026: each player's own deck or draft): from the lobby state's
## `deck_modes` ([host, guest]); this player's seat follows the local choice until the state echoes it. An empty
## seat shows none.
func _sync_seat_decks() -> void:
	if lobby_seat == null or not is_instance_valid(lobby_seat) or lobby_host_seat == null or not is_instance_valid(lobby_host_seat):
		return
	var dm: Array = lobby_state.get("deck_modes", [])
	var mine := String(_options.series.get("deck_mode", ""))
	var host_mode := str(dm[0]) if dm.size() == 2 else ""
	var guest_mode := str(dm[1]) if dm.size() == 2 else ""
	var guest_in := bool(lobby_state.get("guest_joined", false))
	if lobby_role == "host" and lobby_resuming():
		# #53: the saved series' decks, the absent opponent's too.
		var sm: Array = lobby_resume.get("deck_modes", [])
		lobby_host_seat.deck_art = MainMenu.deck_art_of(str(sm[0]) if sm.size() == 2 else "", true)
		lobby_seat.deck_art = MainMenu.deck_art_of(str(sm[1]) if sm.size() == 2 else "", true)
		return
	if lobby_role == "guest":
		if bool(lobby_state.get("spectator", false)) or bool(lobby_state.get("resume", false)):
			mine = guest_mode
		lobby_host_seat.deck_art = MainMenu.deck_art_of(host_mode, true) if bool(lobby_state.get("connected", false)) else ""
		lobby_seat.deck_art = MainMenu.deck_art_of(mine, true) if (guest_in or not bool(lobby_state.get("spectator", false))) else ""
	else:
		lobby_host_seat.deck_art = MainMenu.deck_art_of(mine, true)
		lobby_seat.deck_art = MainMenu.deck_art_of(guest_mode, true) if guest_in else ""


## #53: the resume lobby's look (host): Best of and the decks locked on the saved series' (the other options faded),
## the opponent's seat names the saved opponent (still the open seat: a click opens Steam's invite dialog), and the
## score stands between the seats in place of "VS".
func _show_resume_lobby(leaf: MenuLeaf) -> void:
	lock_series_rows(int(lobby_resume.get("best_of", 3)), true)
	var dm: Array = lobby_resume.get("deck_modes", [])
	if _rows_decks != null and is_instance_valid(_rows_decks):
		_rows_decks.select(DeckModePicker.index_of(str(dm[0]) if dm.size() == 2 else ""))
	_lock_deck_picker(true)
	lobby_seat.set_player(_resume_opponent(), RESUME_INVITE, null, "user-plus", true)
	_set_lobby_score(lobby_resume.get("scores", []), leaf)


## The saved opponent of the resumed series (as seats show names).
func _resume_opponent() -> String:
	var names: Array = lobby_resume.get("names", [])
	return SteamBridge.display_name(String(names[1])) if names.size() > 1 else "Open Seat"


## #53: the lobby's "VS" shows `scores` ([host, guest]) as "1 — 0", or "VS" again when empty. `leaf` is the lobby
## panel (the shown page's when null).
func _set_lobby_score(scores: Array, leaf: MenuLeaf = null) -> void:
	var holder: Node = leaf if leaf != null else page_view
	var seats := holder.find_child("Seats", true, false) if holder != null else null
	if seats == null or seats.get_child_count() < 2 or not (seats.get_child(1) is Label):
		return
	var vs := seats.get_child(1) as Label
	vs.name = "Versus"
	if scores.size() == 2:
		vs.text = "%d — %d" % [int(scores[0]), int(scores[1])]
		vs.add_theme_font_size_override("font_size", RESUME_SCORE_PX)
		vs.add_theme_color_override("font_color", Gilt.GOLD_L)
	else:
		vs.text = "VS"
		vs.remove_theme_font_size_override("font_size")
		vs.remove_theme_color_override("font_color")


## #53: starts a new series of kind `kind` (SavedGames.KIND_SERIES, KIND_ONLINE) by running `fn`; while one of that kind
## is saved it asks first ("Replace saved series?"): the new series replaces it once it is saved (SeriesStore keeps one
## per kind).
func _start_or_replace(kind: String, fn: Callable) -> void:
	if SavedGames.of_kind(SavedGames.entries(), kind).is_empty():
		fn.call()
		return
	ConfirmDialog.open(self, REPLACE_TITLE, "", "Replace", fn, "Keep series", "Series", "danger")


## The seat picture of deck mode `mode` ("starter" -> "stack", "draft" -> "draft", else "" or, for a `seated` player
## who has not chosen yet, "pending": owner, 10 Dec 2026, batch b, #18).
static func deck_art_of(mode: String, seated: bool = false) -> String:
	match mode:
		"starter": return "stack"
		"draft": return "draft"
	return "pending" if seated else ""


## Goes up one page (the crumb); at the top level closes the shown panel.
func back_out() -> void:
	Sfx.play("back")   # F22: the crumb and Esc; coalesced with the crumb's own click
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
		pick(String(MenuCog.SECTION_PARENT[_menu_leaf]))   # group N: Credits goes back to Settings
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


## True for the sections shown centred over the dimmed top level: the cog's and the profile chooser's.
static func is_cog_section(target: String) -> bool:
	return target in CENTRED_SECTIONS


## True while the showcase (the card fan, the Current Series panel) shows: at the top level with no panel, or
## behind a centred section, dimmed with the rest of the menu (owner, 9 Dec 2026, batch 4: the fan dims like the
## menu behind every modal and panel; an undimmed top-level panel, if one is ever shown, hides it).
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


## At the top level hides the showcase while an undimmed panel is shown, and dims the top level behind a cog
## section.
func _mark_active() -> void:
	if _showcase != null:
		_showcase.visible = showcase_shown()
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


## Shows top-level content panel `panel` (or clears the area when null). The cog's sections (`centred`) centre
## themselves on the screen (#21, owner 10 Dec 2026 (b): MenuLeaf.centre; they were moved by a fixed shift from
## their design rects, and measured before the game's theme applied). The panel opens with the Gilt modal's fade and
## settle; the one it replaces fades out where it stood.
func _set_center(panel: Control, _centred: bool = false) -> void:
	var had := false
	for ch in _menu_center.get_children():
		had = true
		_retire(ch as Control)
	_menu_center.position = Vector2.ZERO   # #21: a centred section centres itself on the screen (MenuLeaf.centre)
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
	view.cog.handler = func(): toggle_cog_menu(view.cog)
	MainMenu.shop_link(view, gem_shop_requested.emit)
	banners.clear()
	match p:
		"play":
			_banner_row(view, ["tutorial", "solo", "online"], PLAY_BANNERS_POS, PLAY_BANNER_GAP, 308.0, Vector2(224, 258))
		"online":
			# Owner, 9 Dec 2026, batch 4: Join Game on the left, Host Game on the right.
			_banner_row(view, ["join", "host"], ONLINE_BANNERS_POS, ONLINE_BANNER_GAP, ONLINE_BANNER_W, ONLINE_ART)
		"solo":
			# Owner (9 Dec 2026): Campaign on the left, Versus Bot on the right.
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
		var b := GiltBanner.new(String(d["eyebrow"]), String(d["title"]), MainMenu.card_art(int(d["art"])),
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


## The art texture of card `id` (null when it has none).
static func card_art(id: int) -> Texture2D:
	var p := CardArt.path_for(id)
	return load(p) if ResourceLoader.exists(p) else null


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
	if target in RULELESS_LEAVES:
		leaf.rule.visible = false
		# Batch 4: every page panel has the campaign panels' head (centred, no ×: Esc and the crumb go back).
		leaf.center_head()
	return leaf


## Content panel for `target` (null for an unknown target).
func _leaf_panel(target: String) -> Control:
	var leaf: MenuLeaf
	match target:
		"bot":
			# Versus Bot (owner M8): the Host Game panel's look (host-game.png) with the bot's seat.
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			# Owner, 10 Dec 2026, batch b (#18): the player's own deck or draft, nothing preselected; the bot matches it.
			_series_rows(leaf.body, LOBBY_DECKS_LABEL, true)
			leaf.body.add_child(_seats(_you_seat(), GiltSeat.new("Bot", "", null, "swords")))
			_bot_deck_box(leaf)
			# Batch 4: centred, as the lobby's; the check sits in the body and the panel fits its content (it closes
			# up when the check hides for a draft). Disabled until a deck or draft is chosen (#18).
			# #53: one series at a time: a saved one is replaced (asked first).
			_gate_start(_footer_start(leaf, BOT_START_TEXT, func():
				_start_or_replace(SavedGames.KIND_SERIES, bot_requested.emit), false, true))
			MainMenu.fit_page_leaf(leaf)
		"host_lan":
			if not NetSession.lan_enabled:
				return null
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
			if not NetSession.lan_enabled:
				return null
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
			# Open Seat opens Steam's invite dialog and becomes the guest once they join; Start series
			# enables once the guest is ready. Guest (lobby_role "guest"): the host's settings
			# read-only, the host's seat and yours, Ready up. Friends-only: no public toggle; the close
			# button at the top is the only way out (no Cancel).
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			# Owner, 10 Dec 2026: each player picks their own deck or draft (the seats show both choices); batch b
			# (#18): nothing is preselected, for the host or the guest.
			_series_rows(leaf.body, LOBBY_DECKS_LABEL, true)
			if lobby_role == "guest":
				lobby_host_seat = GiltSeat.new("Host", "Connecting…", null, "loader", true)
				lobby_host_seat.name = "HostSeat"
				lobby_seat = _you_seat("Guest")
				leaf.body.add_child(_seats(lobby_host_seat, lobby_seat))
				lobby_button = _footer_start(leaf, "Ready up", func():
					lobby_ready_toggled.emit(not bool(lobby_state.get("guest_ready", false))), false, true)
				lobby_button.name = "ReadyUp"
				lock_series_rows(0, false)
				_lock_deck_picker(true)
			else:
				lobby_host_seat = _you_seat("Host")
				lobby_seat = GiltSeat.new("Open Seat", "Invite a friend", null, "user-plus", true)
				lobby_seat.name = "OpenSeat"
				lobby_seat.clickable = true
				lobby_seat.pressed.connect(pick.bind("invite"))
				leaf.body.add_child(_seats(lobby_host_seat, lobby_seat))
				if not lobby_resume.is_empty():
					# #53: a saved multiplayer series: its settings locked, its opponent's seat, Resume series.
					lobby_button = _footer_start(leaf, RESUME_START_TEXT, steam_host_requested.emit, false, true)
					_show_resume_lobby(leaf)
				else:
					# #53: one multiplayer series at a time: a saved one is replaced (asked first).
					lobby_button = _footer_start(leaf, HOST_START_TEXT, func():
						_start_or_replace(SavedGames.KIND_ONLINE, steam_host_requested.emit), false, true)
			lobby_button.disabled = true
			_sync_seat_decks()
			MainMenu.fit_page_leaf(leaf)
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
			r.size.y = minf(r.size.y, 28.0 + 41.0 + 18.0 + n * GiltLessonList.ROW_H + (n - 1) * 8.0 + 28.0 + 6.0)
			leaf.set_rect(r)
		"campaign":
			leaf = _campaign_panel(target)
		"saves":
			# Saved games (#53, owner 10 Dec 2026 (b); was Saved Series): the series, the campaign run and the
			# multiplayer series that can be continued, the most recently played first.
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 10)
			SavedSeriesList.add_to(leaf.body, SavedGames.entries(), resume_game, delete_game)
			# Batch 4 (design review M5): no footer Close; the × closes it. The panel fits its rows, centred (#21).
			leaf.centre(true)
		"settings", "customisation", "credits", "stats":
			return MenuCog.build_section(target, self)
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


## Fits page panel `leaf` (New series, Lobby) to its content, its top kept (batch 4, design review M9: no empty
## band above the footer).
static func fit_page_leaf(leaf: MenuLeaf) -> void:
	if not is_instance_valid(leaf):
		return
	var r := leaf.rect
	r.size.y = ceilf(leaf.panel.get_combined_minimum_size().y)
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
## `unchosen` (owner, 10 Dec 2026, batch b, #18: the lobby and Versus Bot "should not preselect one of these options by
## default"): the panel opens with no deck mode chosen (SessionOptions' "deck_mode" ""), until a tile is picked.
func _series_rows(v: VBoxContainer, decks_label: String = "Decks", unchosen: bool = false) -> void:
	var opts := _options.series
	if unchosen and not (keep_choices and String(opts.get("deck_mode", "")) in Series.DECK_MODES):
		opts["deck_mode"] = ""
	elif not (String(opts.get("deck_mode", "")) in Series.DECK_MODES):
		opts["deck_mode"] = "starter"   # the (switched-off) Host LAN panel shows and keeps a choice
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
	var dm := DeckModePicker.new(DeckModePicker.index_of(String(opts.get("deck_mode", ""))) if unchosen else \
		(0 if String(opts.get("deck_mode", "starter")) != "draft" else 1))
	_rows_decks = dm
	dm.chosen.connect(func(i):
		opts["deck_mode"] = DeckModePicker.mode_of(i)
		series_options_changed.emit()
		_sync_seat_decks()
		if page == "host" and lobby_role == "guest" and not lobby_state.is_empty():
			set_lobby(lobby_state))   # Ready up follows the guest's choice at once
	v.add_child(_field(decks_label, dm))


## Keeps start button `b` disabled while no deck mode is chosen (#18; Versus Bot: the lobby's buttons follow the lobby
## state, set_lobby).
func _gate_start(b: GiltButton) -> void:
	var sync := func():
		if is_instance_valid(b):
			b.disabled = not (String(_options.series.get("deck_mode", "")) in Series.DECK_MODES)
	series_options_changed.connect(sync)
	b.tree_exiting.connect(func(): if series_options_changed.is_connected(sync): series_options_changed.disconnect(sync))
	sync.call()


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
## panels have none: their close button is enough, owner M7). At the footer's right, or centred under the
## panel when `centred` (owner, 9 Dec 2026: the lobby's Start battle and Ready up).
func _footer_start(leaf: MenuLeaf, text: String, fn: Callable, cancel: bool = true, centred: bool = false) -> GiltButton:
	if centred:
		leaf.footer.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		leaf.add_footer_spacer()
	if cancel:
		leaf.add_close("Cancel")
	var b := GiltButton.new(text, "primary")
	b.name = "Start"
	EnterKey.flag(b)   # owner, 14 Dec 2026 (#21): Enter presses the panel's start banner
	b.custom_minimum_size = START_SIZE
	b.set_meta(Sfx.FAMILY_META, "primary")
	b.pressed.connect(func():
		if not b.disabled:   # a disabled button's pressed may still be emitted from code
			fn.call())
	leaf.footer.add_child(b)
	return b


## Campaign (owner, 8 Dec 2026; the owner's feedback of 9 Dec 2026): a small panel. No run saved: "New campaign"
## with Options and Start run. Options opens a small dialog with the seed (optional: empty = a random seed; the
## same seed gives the same map, rooms and offers, so players can share a run). A run saved (owner, 9 Dec 2026,
## second notes): "Current campaign", the run's floor, HP and gold (coins) as icons and figures, centred, and two
## buttons: Abandon (ember; asks "Abandon campaign?", then deletes the save and shows the new-campaign panel)
## and Continue (gold).
## Owner, 9 Dec 2026, batch 4: both panels have a centred header and no close button (Esc and the crumb go
## back, as on every page), no seed (it lives in Options only), and their buttons centred.
func _campaign_panel(target: String) -> MenuLeaf:
	var leaf := _leaf(target)
	_campaign_leaf = leaf
	leaf.center_head()
	leaf.body.add_theme_constant_override("separation", 22)
	leaf.footer.alignment = BoxContainer.ALIGNMENT_CENTER
	MainMenu._nudge_pair(leaf.footer)
	var run := CampaignRun.saved_summary()
	if not run.is_empty():
		leaf.set_title(CAMPAIGN_SAVED_TITLE)
		var well := HBoxContainer.new()
		well.name = "SavedRun"
		well.alignment = BoxContainer.ALIGNMENT_CENTER
		well.add_theme_constant_override("separation", 36)
		var floor_stat := _run_stat("crown", "%d / %d" % [int(run["floor"]), int(run["floors"])])
		floor_stat.name = "Floor"
		well.add_child(floor_stat)
		var hp_stat := _run_stat("heart", "%d / %d" % [int(run["hp"]), int(run["max_hp"])])
		hp_stat.name = "HP"
		well.add_child(hp_stat)
		var gold_stat := _run_stat("coins", GemBank.text(int(run["gold"])))
		gold_stat.name = "Gold"
		well.add_child(gold_stat)
		leaf.body.add_child(well)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 2)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		leaf.body.add_child(gap)
		var ab := GiltButton.new("Abandon", "danger")
		ab.name = "Abandon"
		ab.custom_minimum_size = Vector2(170, 48)
		ab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ab.set_meta(Sfx.FAMILY_META, "danger")
		ab.pressed.connect(confirm_abandon_campaign)
		leaf.footer.add_child(ab)
		var go := GiltButton.new("Continue", "primary")
		go.name = "Continue"
		EnterKey.flag(go)   # owner, 14 Dec 2026 (#21): Enter continues the saved run
		go.custom_minimum_size = Vector2(220, START_SIZE.y)
		go.set_meta(Sfx.FAMILY_META, "primary")
		go.pressed.connect(campaign_resume_requested.emit)
		leaf.footer.add_child(go)
		_fit_campaign()
		return leaf
	# The title and the buttons only (the empty body keeps the gap between them).
	var opts := GiltButton.new("Options", "secondary")
	opts.name = "Options"
	opts.custom_minimum_size = Vector2(170, 48)
	opts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opts.pressed.connect(open_campaign_options)
	leaf.footer.add_child(opts)
	var fresh := GiltButton.new("Start run", "primary")
	fresh.name = "StartRun"
	EnterKey.flag(fresh)   # owner, 14 Dec 2026 (#21): Enter starts the run
	fresh.custom_minimum_size = Vector2(220, START_SIZE.y)
	fresh.set_meta(Sfx.FAMILY_META, "primary")
	fresh.pressed.connect(func(): campaign_new_requested.emit(campaign_seed))
	leaf.footer.add_child(fresh)
	_fit_campaign()
	return leaf


## Moves a centred footer's button pair PAIR_NUDGE px right (a fixed lead-in before the pair; the footer's
## separation counts in it).
static func _nudge_pair(footer: HBoxContainer) -> void:
	var lead := Control.new()
	lead.name = "Nudge"
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.custom_minimum_size.x = maxf(0.0, PAIR_NUDGE * 2.0 - float(footer.get_theme_constant("separation")))
	footer.add_child(lead)


## Asks "Abandon campaign?" (the shared ConfirmDialog, the cancel holding the focus); Abandon runs
## abandon_campaign.
func confirm_abandon_campaign() -> ConfirmDialog:
	if _abandon_confirm != null and is_instance_valid(_abandon_confirm):
		_abandon_confirm.close(false)
	_abandon_confirm = ConfirmDialog.open(self, ABANDON_TITLE, "", ABANDON_WORD, abandon_campaign, "Cancel", "Campaign", "danger")
	return _abandon_confirm


## Abandons the saved campaign run: banks its gems and deletes its save, rebuilds the top level (Continue follows the saves)
## and, on the Campaign page, puts the new-campaign panel in place of the run's.
func abandon_campaign() -> void:
	CampaignRun.abandon_saved()   # its gems so far are still paid (owner, 10 Dec 2026)
	_build_root()
	if _menu_leaf == "saves":
		# #53: abandoned from Saved games: the list without it (closed when nothing is left).
		if SavedGames.entries().is_empty():
			step_back()
		else:
			_set_center(_leaf_panel("saves"), true)
		return
	if page != "campaign" or _campaign_leaf == null or not is_instance_valid(_campaign_leaf):
		return
	var old := _campaign_leaf
	var holder := old.get_parent()
	var leaf := _campaign_panel("campaign")
	leaf.close_requested.connect(step_back)
	if holder == null:
		old.queue_free()
		return
	holder.remove_child(old)
	old.queue_free()
	leaf.open(holder)


## Fits the campaign panel's height to its content.
func _fit_campaign() -> void:
	if _campaign_leaf == null or not is_instance_valid(_campaign_leaf):
		return
	var saved := _campaign_leaf.body.get_node_or_null("SavedRun") != null
	var r: Rect2 = LEAF_RECTS["campaign_saved" if saved else "campaign"]
	r.size.y = ceilf(_campaign_leaf.panel.get_combined_minimum_size().y)
	_campaign_leaf.set_rect(r)


## The campaign's Options dialog (owner, 9 Dec 2026): for now the seed of the next new run (empty = random),
## kept as it is typed (Done, Enter, Esc and the close button all keep it). Batch 4: the only place the seed
## shows before a run starts.
func open_campaign_options() -> GiltModal:
	var m := GiltModal.new("", "Options", Vector2(460, 240), true)
	m.name = "CampaignOptions"
	m.scrim_closes = true
	var seed := GiltField.new("Random", "shuffle", 300.0)
	seed.name = "Seed"
	seed.max_length = 12
	seed.set_value(CampaignRun.pretty_code(campaign_seed))
	seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.body.add_child(_field("Seed", seed))
	seed.text_changed.connect(func(t: String) -> void:
		campaign_seed = CampaignRun.normalise_code(t))
	seed.text_submitted.connect(func(_t): m.close())
	# Done is the footer's one button: centred (batch 4).
	var done := GiltButton.new("Done", "primary")
	done.name = "Done"
	EnterKey.flag(done)
	done.custom_minimum_size = Vector2(160, 48)
	done.set_meta(Sfx.FAMILY_META, "primary")
	done.pressed.connect(m.close)
	m.footer.add_child(done)
	m.panel_size.y = ceilf(m.panel.get_combined_minimum_size().y)
	_open_dialog(m)
	seed.grab_focus.call_deferred()
	return m


## One figure of the saved run: a gold icon and its value (gold is "coins", owner 9 Dec 2026).
static func _run_stat(icon: String, value: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Gilt.icon_rect(icon, 18.0, Gilt.GOLD))
	var l := Gilt.heading(value, 18, Gilt.IVORY, 2.0, false)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


## J24: the "Choose the bot's deck" toggle of Versus Bot, shown while Custom decks is chosen (a draft
## has no deck to choose) and remembered for this viewer (SessionOptions). Batch 4 (owner, 9 Dec 2026): under the
## seats, in the body (the footer's Start series stays centred), and the panel fits it (design review M9).
## Owner, 10 Dec 2026, batch b (#19): while the check is on, the row also shows the owner's warning "You will not earn
## gems or card progress from this duel" (SeriesGems.NO_GEMS_WARNING; card progress added 11 Dec 2026) in ember with
## the alert icon, right of the check, fading in; the series then pays nothing (SeriesGems.pays_view) and counts no
## card mastery (StatsObserver.counts_mastery). Shown only once Custom decks is chosen (#18: nothing preselected).
func _bot_deck_box(leaf: MenuLeaf) -> GiltCheck:
	var row := HBoxContainer.new()
	row.name = "BotDeckRow"
	row.add_theme_constant_override("separation", 18)
	var warn := HBoxContainer.new()
	warn.name = "NoGemsWarning"
	warn.add_theme_constant_override("separation", 8)
	warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.alignment = BoxContainer.ALIGNMENT_END
	var wi := Gilt.icon_rect(NO_GEMS_ICON, 16.0, NO_GEMS_COLOR)
	wi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.add_child(wi)
	var wl := Gilt.eyebrow(SeriesGems.NO_GEMS_WARNING, 16, NO_GEMS_COLOR, 0.5)
	wl.name = "Text"
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.add_child(wl)
	var show_warn := func(on: bool, animate: bool):
		if not is_instance_valid(warn):
			return
		warn.visible = on
		if on and animate and not UIStyle.reduce_motion:
			warn.modulate.a = 0.0
			warn.create_tween().tween_property(warn, "modulate:a", 1.0, UIStyle.dur(0.2))
		else:
			warn.modulate.a = 1.0
	var cb := _check("Choose the bot's deck", _options.choose_bot_deck, func(on: bool):
		_options.set_choose_bot_deck(on)
		show_warn.call(on, true))
	cb.name = "ChooseBotDeck"
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(cb)
	row.add_child(warn)
	show_warn.call(_options.choose_bot_deck, false)
	var sync := func():
		if is_instance_valid(cb):
			cb.visible = String(_options.series.get("deck_mode", "")) == "starter"
			row.visible = cb.visible
	series_options_changed.connect(sync)
	cb.tree_exiting.connect(func(): if series_options_changed.is_connected(sync): series_options_changed.disconnect(sync))
	sync.call()
	leaf.body.add_child(row)
	# Design review M9: the panel closes up when the check hides (a draft) and opens again when it shows.
	cb.visibility_changed.connect(func(): MainMenu.fit_page_leaf.call_deferred(leaf))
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
