class_name MainMenu
extends Control
## The main menu (Gilt redesign, owner 5 Dec 2026; main-menu.png, settings.png, customisation.png,
## statistics.png, host-game.png). Two views over the menu painting (GiltBackdrop "menu"):
##
## - The top level: the top bar (placeholder coins, the player's name, placeholder rank and round
##   avatar, the settings gear), the LEGION title block, the Continue Series banner (only while a
##   series is saved: it resumes the newest), the menu items with italic sub lines where they carry
##   real data, the build foot, and on the right three fanned cards and, while a series is saved, the
##   Current Series panel (clicking it lists every saved series).
## - A sub-level (Play, Decks, Options): the side nav (logo block, "< PLAY" crumb, items, identity foot)
##   and the chosen item's content panel on the right at its design rect (MenuLeaf).
##
## Menu tree (owner, 5 Dec): Continue series | Play (Tutorial, Host game, Join game, Play vs Bot,
## Hot-seat, Host LAN, Join LAN) | Decks (Deck builder, Card list, Statistics) | Collection (the card
## list) | Options (Settings, Customisation, Credits) | Quit. Edits the shared SessionOptions;
## everything that leaves the menu is a signal handled by Main.
##
## Esc (Main forwards it to step_back) and a panel's Close close the shown panel and stay in the level;
## Esc again (or the crumb) returns to the top level.

## Emitted when a game against the bot is chosen.
signal bot_requested
## Emitted when a hot-seat game is chosen.
signal hotseat_requested
## Emitted to host a LAN game on a port.
signal lan_host_requested(port: int)
## Emitted to join a LAN game.
signal lan_join_requested(host: String, port: int)
## Emitted to host a Steam lobby.
signal steam_host_requested
## Emitted to browse Steam lobbies.
signal steam_browse_requested
## Emitted to resume a saved series.
signal resume_requested(id: String, mode: String)
## Emitted to delete a saved series.
signal delete_save_requested(id: String)
## Emitted to open the deck builder (the deck list page once it exists).
signal deck_builder_requested
## Emitted to open the card list.
signal card_list_requested
## Emitted to start the guided tutorial at lesson `lesson` (F03-15).
signal tutorial_requested(lesson: int)
## Emitted when the series length or deck mode changes.
signal series_options_changed

## Menu tree: level -> items [label, target]. A target starting with "@" opens a sub-level; any
## other is an action or a content panel. "resume" is the top level's Continue Series banner.
const MENU := {
	"root": [["Continue series", "resume"], ["Play", "@play"], ["Decks", "@decks"], ["Collection", "cards"],
		["Options", "@options"], ["Quit", "quit"]],
	"play": [["Tutorial", "tutorial"], ["Host game", "host_online"], ["Join game", "join_online"], ["Play vs Bot", "bot"],
		["Hot-seat", "hotseat"], ["Host LAN", "host_lan"], ["Join LAN", "join_lan"]],
	"decks": [["Deck builder", "builder"], ["Card list", "cards"], ["Statistics", "stats"]],
	"options": [["Settings", "settings"], ["Customisation", "customisation"], ["Credits", "credits"]],
}
## Top-level item offered first to a profile that has not played yet (F04-09); opens lesson 1.
const PLAY_TUTORIAL_ITEM := ["Tutorial", "play_tutorial"]   # P batch (owner, 18 Nov): one word

## Layout of the top level (main-menu.png, 1600 x 1000).
const TITLE_POS := Vector2(120, 150)
const LOGO_PX := 112
const EYEBROW_PX := 17
const RULE_W := 440.0
const MENU_POS := Vector2(120, 372)
const MENU_W := 440.0
const MENU_GAP := 6
const CONTINUE_SIZE := Vector2(400, 76)
const CONTINUE_GAP := 14
const ITEM_PX := 22
const FOOT_POS := Vector2(120, 948)
const STATUS_POS := Vector2(120, 918)
const SERIES_POS := Vector2(850, 740)

## Content panel rects (the designs'); every Options section is OPTIONS_PANEL_W wide.
const LEAF_RECTS := {
	"settings": Rect2(620, 160, 920, 680), "credits": Rect2(620, 160, 920, 680),
	"customisation": Rect2(620, 70, 920, 860), "stats": Rect2(620, 150, 920, 700),
	"host_online": Rect2(700, 150, 780, 700), "bot": Rect2(700, 150, 780, 700), "hotseat": Rect2(700, 150, 780, 700),
	"host_lan": Rect2(700, 150, 780, 700), "tutorial": Rect2(700, 150, 780, 700), "join_lan": Rect2(700, 300, 780, 400),
	"saves": Rect2(760, 150, 780, 700),
}
const OPTIONS_PANEL_W := 920.0
const OPTIONS_LEAVES := ["settings", "customisation", "credits"]
## Each panel's eyebrow: [section, context] ("OPTIONS · THIS DEVICE").
const LEAF_TAGS := {
	"bot": ["Play", "Against the bot"], "hotseat": ["Play", "This screen"],
	"host_lan": ["Play", "LAN"], "join_lan": ["Play", "LAN"],
	"host_online": ["Play online", "Steam lobby"], "join_online": ["Play online", "Steam lobbies"],
	"tutorial": ["Play", "Guided lessons"], "saves": ["Continue", "Saved series"],
	"settings": ["Options", "This device"], "customisation": ["Options", "Table & cards"],
	"credits": ["Options", "Assets & licences"], "stats": ["Decks", ""],
}
const LEAF_TITLES := {
	"bot": "Play vs Bot", "hotseat": "Hot-seat", "host_lan": "Host LAN", "join_lan": "Join LAN",
	"host_online": "Host Game", "tutorial": "Tutorial", "saves": "Saved Series", "settings": "Settings",
	"customisation": "Customisation", "credits": "Credits",
}
## Third-party asset credits shown under Options > Credits (data/credits.json).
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
## View cross-fade and the per-item stagger of a level's items.
const FADE_TIME := 0.2
const STAGGER := 0.035

## The menu backdrop (static, J2: never animates its transform). Its child 0 is the painting.
var backdrop: Control
## Notices from Main (a failed Steam action, an unreadable save), at the foot of either view.
var status_label: Label
var top_bar: GiltTopBar
## The sub-level side nav (null at the top level).
var side_nav: GiltSideNav
var card_fan: MenuCardFan
var series_panel: MenuSeriesPanel
var continue_button: GiltButton

var _options: SessionOptions
var _menu_path: Array = ["root"]
var _menu_leaf: String = ""
## The top level's items (the Continue banner and the MenuItems).
var _menu_list: VBoxContainer
## Holds the shown content panel (a MenuLeaf) or nothing.
var _menu_center: Control
var _root_view: Control
var _sub_view: Control
var _showcase: Control


func _init(options: SessionOptions) -> void:
	_options = options
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.install_button_sounds()
	_build()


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
	var title := GiltLogo.block(LOGO_PX, EYEBROW_PX, RULE_W, 7.0, 14.0, 14)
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
	_sub_view = _full("SubView")
	add_child(_sub_view)
	_menu_center = _full("Center")
	add_child(_menu_center)
	status_label = Gilt.eyebrow("", 14, Gilt.BAD.lerp(Gilt.PARCH, 0.25), 0.5)
	status_label.name = "Status"
	status_label.position = STATUS_POS
	status_label.size = Vector2(460, 20)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(status_label)
	_build_menu_level(false)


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
## placeholder rank with the round avatar, and the settings gear (opens Options > Settings).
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
	var gear := GiltIconButton.new("settings", 20.0)
	gear.name = "SettingsGear"
	gear.tooltip_text = "Settings"
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gear.pressed.connect(open_settings)
	acct.add_child(gear)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 4)   # the design's 56 px inset (the bar keeps 48)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(acct)
	tb.right_box.add_child(m)
	# GiltTopBar lays its slots out on resize only; place the slot again once its content is measured.
	tb.right_box.minimum_size_changed.connect(func(): tb._layout.call_deferred())
	tb._layout.call_deferred()
	return tb


## F1 (owner feedback 20 Oct): the identity lines at the foot of the top level: why Steam is not
## available (when it is not; with Steam up the top bar shows the player's name) and the build
## version (application/config/version). The persona is read live, never stored.
static func identity_block() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "IdentityBlock"
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not SteamBridge.available():
		var msg := Gilt.eyebrow(SteamBridge.describe(), 13, Gilt.DIM, 1.0)
		msg.name = "SteamState"
		box.add_child(msg)
	var ver := Gilt.eyebrow("Build version %s" % SteamBridge.build_version(), 13, Gilt.DIM, 2.0)
	ver.name = "BuildVersion"
	box.add_child(ver)
	return box


# ---------------------------------------------------------------- levels

## Builds the current level: the top level's items and showcase, or a sub-level's side nav.
## `animate` fades the view in and staggers its items.
func _build_menu_level(animate: bool = true) -> void:
	var level: String = _menu_path[-1]
	if level == "root":
		_free_children(_sub_view)
		side_nav = null
		_build_root()
		_root_view.visible = true
		_show_view(_root_view, animate)
	else:
		_root_view.visible = false
		_free_children(_sub_view)
		var names: Array = MENU[level].map(func(it): return String(it[0]))
		side_nav = GiltSideNav.new(level.capitalize(), names, _leaf_index(level))
		side_nav.crumb.set_meta(Sfx.BUTTON_META, "back")
		# Design pitch (settings.png): a 17 px crumb line and 55 px between items.
		side_nav.crumb.height = 17.0
		var logo := side_nav.get_node_or_null("LogoBlock")
		if logo != null:
			MainMenu.seat_logo(logo, 72)
		for it in side_nav.items:
			it.set_meta(Sfx.BUTTON_META, "click_primary")
			it.pad_y = 11.5
			it._refit()
		side_nav.item_pressed.connect(func(i: int): pick(String(MENU[level][i][1])))
		side_nav.back_pressed.connect(back_out)
		_sub_view.add_child(side_nav)
		_show_view(_sub_view, animate)
		if animate and not UIStyle.reduce_motion:
			for i in side_nav.items.size():
				var it: Control = side_nav.items[i]
				it.modulate.a = 0.0
				var tw := it.create_tween()
				tw.tween_interval(STAGGER * i)
				tw.tween_property(it, "modulate:a", 1.0, FADE_TIME)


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
		var mi := MenuItem.new(String(it[0]), ITEM_PX, false, root_sub(target, saves))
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
## that has not played (F04-09), then Play, Decks, Collection, Options and Quit.
func root_items(saves: Array) -> Array:
	var items: Array = []
	for it in MENU["root"]:
		if it[1] == "resume" and saves.is_empty():
			continue
		items.append(it)
	if not PlayerProgress.has_played():
		var at := 1 if (not items.is_empty() and items[0][1] == "resume") else 0
		items.insert(at, PLAY_TUTORIAL_ITEM)
	return items


## The italic sub line of top-level item `target`, only where it carries real data: the next series'
## length and decks, the number of saved decks, the collection (placeholder count, owner 5 Dec).
func root_sub(target: String, _saves: Array = []) -> String:
	match target:
		"@play":
			return "%s  ·  %s" % [best_of_text(int(_options.series.get("best_of", 3))),
				"Draft" if String(_options.series.get("deck_mode", "starter")) == "draft" else "Custom decks"]
		"@decks":
			var n := DeckStore.list().size()
			if n == 0:
				return ""
			return "%d saved deck%s" % [n, "" if n == 1 else "s"]
		"cards":
			CardDB.ensure_loaded()
			var total := CardDB.collectible().size()
			return "%d / %d cards" % [mini(PlayerProfile.COLLECTED, total), total]
	return ""


## "Single game" / "Best of 3".
static func best_of_text(n: int) -> String:
	return "Single game" if n <= 1 else "Best of %d" % n


## Index of the shown content panel's item in `level` (-1 when none is shown).
func _leaf_index(level: String) -> int:
	var list: Array = MENU.get(level, [])
	for i in list.size():
		if String(list[i][1]) == _menu_leaf:
			return i
	return -1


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


## Chooses menu target `target`: "@level" opens a sub-level, "resume" continues the newest saved
## series, "quit" / "builder" / "cards" / "play_tutorial" / "join_online" act, any other target shows
## its content panel.
func pick(target: String) -> void:
	# F25: the item's own click is the sound (Sfx's button hook).
	if target.begins_with("@"):
		_menu_path.append(target.substr(1))
		_menu_leaf = ""
		_set_center(null)
		_build_menu_level()
		return
	match target:
		"quit":
			get_tree().quit()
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
		"join_online":
			# P batch (owner, 18 Nov): Join game opens the public lobby browser straight away (Main
			# shows it where the content panels sit); friends' invites are accepted in the Steam overlay.
			_menu_leaf = ""
			_set_center(null)
			_mark_active()
			steam_browse_requested.emit()
			_track_lobby_list()
		_:
			var panel := _leaf_panel(target)
			if panel == null:
				return
			_menu_leaf = target
			_mark_active()
			_set_center(panel)


## Opens Options > Settings (the top bar's gear).
func open_settings() -> void:
	_menu_path = ["root", "options"]
	_menu_leaf = ""
	_set_center(null)
	_build_menu_level()
	pick("settings")


## While Main's lobby browser is open, the side nav marks Join game.
func _track_lobby_list() -> void:
	var host := get_parent()
	if host == null or side_nav == null:
		return
	for c in host.get_children():
		if c is LobbyListPanel and not c.is_queued_for_deletion():
			var idx := _index_of("join_online")
			side_nav.set_active(idx)
			c.tree_exited.connect(func():
				if is_instance_valid(self) and side_nav != null and _menu_leaf == "":
					side_nav.set_active(-1))


func _index_of(target: String) -> int:
	var list: Array = MENU.get(_menu_path[-1], [])
	for i in list.size():
		if String(list[i][1]) == target:
			return i
	return -1


## Marks the shown panel's item in the side nav; at the top level hides the showcase while a panel
## (the saved series) is shown.
func _mark_active() -> void:
	if side_nav != null:
		side_nav.set_active(_leaf_index(_menu_path[-1]))
	if _showcase != null:
		_showcase.visible = _menu_leaf == ""


## Goes up one menu level (the crumb).
func back_out() -> void:
	Sfx.play("back")   # F22: the crumb and Esc; coalesced with the crumb's own click
	if _menu_path.size() > 1:
		_menu_path.pop_back()
	_menu_leaf = ""
	_set_center(null)
	_build_menu_level()


## Esc (and a panel's Close): closes the shown panel and stays in its level, else goes up one level
## (nothing at the top level).
func step_back() -> void:
	if _menu_leaf != "":
		Sfx.play("back")   # F22
		_menu_leaf = ""
		_set_center(null)
		_mark_active()
	elif _menu_path.size() > 1:
		back_out()


## Shows content panel `panel` (or clears the area when null). The panel opens with the Gilt modal's
## fade and settle; the one it replaces fades out where it stood.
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
	if old == null:
		return
	_menu_center.remove_child(old)
	if UIStyle.reduce_motion or not is_inside_tree():
		old.queue_free()
		return
	add_child(old)
	move_child(old, _menu_center.get_index() + 1)
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in old.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.set_process_unhandled_input(false)
	old.set_process_input(false)
	var tw := old.create_tween()
	tw.tween_property(old, "modulate:a", 0.0, UIStyle.dur(0.12))
	tw.tween_callback(old.queue_free)


# ---------------------------------------------------------------- content panels

## The [section, context] eyebrow of panel `target`.
static func leaf_tags(target: String) -> Array:
	var t: Array = LEAF_TAGS.get(target, ["Main menu", ""])
	return [String(t[0]), String(t[1])]


## A content panel for `target` at its design rect with its eyebrow and title.
static func _leaf(target: String) -> MenuLeaf:
	var tags := leaf_tags(target)
	var eb := String(tags[0]) + ("  ·  " + String(tags[1]) if String(tags[1]) != "" else "")
	var leaf := MenuLeaf.new(eb, String(LEAF_TITLES.get(target, target.capitalize())), LEAF_RECTS.get(target, Rect2(700, 150, 780, 700)))
	leaf.name = "Leaf_" + target
	return leaf


## Content panel for `target` (null for an unknown target).
func _leaf_panel(target: String) -> Control:
	var leaf: MenuLeaf
	match target:
		"bot":
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			leaf.body.add_child(_seats(_you_seat(), GiltSeat.new("Bot", "", null, "swords")))
			_bot_deck_box(leaf)
			_footer_start(leaf, "Start series", bot_requested.emit)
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
			leaf = _leaf(target)
			leaf.body.add_theme_constant_override("separation", 22)
			_series_rows(leaf.body)
			leaf.body.add_child(_seats(_you_seat("Host"), GiltSeat.new("Open Seat", "", null, "user-plus", true)))
			var pub := _check("List my lobby publicly", bool(_options.series.get("public_lobby", false)),
				func(on): _options.series["public_lobby"] = on)
			pub.name = "PublicLobby"
			leaf.footer.add_child(pub)
			_footer_start(leaf, "Host lobby", steam_host_requested.emit)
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
			return StatsDialog.make()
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
	v.add_theme_constant_override("separation", 10)
	v.add_child(Gilt.eyebrow(label.to_upper(), 13, Gilt.GOLD, 4.0))
	v.add_child(ctl)
	return v


## Series length and deck mode pickers shared by every "start a series" panel.
func _series_rows(v: VBoxContainer) -> void:
	var opts := _options.series
	# J26 (owner, 22 Oct): the draft composition is fixed; a stale count from before J26 is dropped.
	opts.erase("draft_quota")
	var labels: Array = []
	for n in SessionOptions.BEST_OF_CHOICES:
		labels.append(best_of_text(n))
	var bo := GiltSegments.new(labels, maxi(0, SessionOptions.BEST_OF_CHOICES.find(int(opts["best_of"]))))
	bo.name = "SeriesLength"
	bo.chosen.connect(func(i):
		opts["best_of"] = SessionOptions.BEST_OF_CHOICES[i]
		series_options_changed.emit())
	v.add_child(_field("Series length", bo))
	var dm := GiltSegments.new(["Custom decks", "Draft"], 0 if String(opts["deck_mode"]) == "starter" else 1)
	dm.name = "DeckMode"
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


## The footer's Cancel and the primary start banner (300 x 57) running `fn`.
func _footer_start(leaf: MenuLeaf, text: String, fn: Callable) -> GiltButton:
	leaf.add_footer_spacer()
	leaf.add_close("Cancel")
	var b := GiltButton.new(text, "primary")
	b.name = "Start"
	b.custom_minimum_size = START_SIZE
	b.set_meta(Sfx.FAMILY_META, "primary")
	b.pressed.connect(func(): fn.call())
	leaf.footer.add_child(b)
	return b


## J24: the "Choose the bot's deck" toggle of Play vs Bot, shown while Custom decks is chosen (a
## draft has no deck to choose) and remembered for this viewer (SessionOptions).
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
