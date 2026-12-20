class_name Main
extends Control
## Entry scene (res://main.tscn): the screen switcher. One screen shows at a time: a menu screen (`menu`, shown with
## show_screen) or the game screen of the play session (SessionLauncher). Every change goes through `go` (or `go_next`),
## which fades to black, builds the next screen and fades back in. What happens from screen to screen of a campaign run is
## CampaignFlow's, and of a lobby LobbyFlow's. Main also handles the command line, Steam invites and the window's close
## button.
##
## Dev drivers (src/dev) and tests reach in through the members kept here: `screen`, `local_host`, `menu`, `opts`,
## `campaign_flow`, `show_menu`, ...

const DEV_SAVES_DIR := "user://dev_saves"
## The game's full title. The project name stays "Legion": it names the exported files, the
## macOS app bundle and the save folder, where a colon is not allowed.
const FULL_TITLE := "Legion: Rise of the Order"
## The dev hooks of the command line (drivers, `--debug-margins`). An export has no src/dev, so there they do nothing.
const DEV_HOOKS := "res://src/dev/dev_drivers.gd"
## `-- --calm`: reduced motion for a scripted run only (the saved setting is left alone).
const CALM_FLAG := "--calm"
## Frame cap while the window is in the background.
const BACKGROUND_FPS := 30
## The shown screen that is not a game (null during a game).
var menu: Control
## Choices for the next series, shared with the menu and the session launcher.
var options := SessionOptions.new()

## The campaign's screens; `campaign_flow.run` is the run being played.
var campaign_flow: CampaignFlow

var _sessions: SessionLauncher
var _lobby: LobbyFlow
var _fader := ScreenFader.new()
var _confirm_panel: ConfirmDialog
var _auto_started := false
var _backgrounded := false
var _foreground_max_fps := 0

## Game screen of the live session (or null).
var screen: GameScreen:
	get: return _sessions.screen
	set(v): _sessions.screen = v
## LocalHost of a bot / campaign / tutorial session (or null).
var local_host: LocalHost:
	get: return _sessions.local_host
	set(v): _sessions.local_host = v
## NetSession of a LAN / Steam session (or null).
var net: NetSession:
	get: return _sessions.net
	set(v): _sessions.net = v
## Series config of the menu pickers (best_of, deck_mode, names, ...).
var opts: Dictionary:
	get: return options.series
	set(v): options.series = v


func _init() -> void:
	_sessions = SessionLauncher.new(self, options)
	_sessions.menu_requested.connect(_on_menu_requested)
	_sessions.leave_requested.connect(func(): go(show_menu))
	_sessions.retry_requested.connect(_on_retry_requested)
	_lobby = LobbyFlow.new(self, _sessions)
	campaign_flow = CampaignFlow.new(self, _sessions)
	add_child(campaign_flow)


func _ready() -> void:
	theme = UIStyle.make_theme()
	UIStyle.apply_aa()
	Sfx.install_button_sounds()   # every button's click, from one place
	CursorSkin.install()   # the gilded cursors (or the system's, per Settings)
	MasteryWatch.prime()   # card mastery tiers as the app starts: only later tier-ups are announced (MasteryNotice)
	get_tree().set_auto_accept_quit(false)   # closing the window is handled in _notification
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title(FULL_TITLE)
	var args := OS.get_cmdline_user_args()
	var scripted := _scripted(args)
	# Saved window mode (scripted runs keep their own window size).
	if not scripted:
		UIStyle.apply_window_mode()
	if "--telemetry-status" in args or "--telemetry-status" in OS.get_cmdline_args():
		# Developer check of which label this build records (Legion-playtest-<v> vs Legion-dev-<v>); no UI.
		var c := TelemetryConfig.resolve()
		print("telemetry: environment=%s target=%s enabled=%s" % [c.environment, c.target, c.enabled])
		get_tree().quit()
		return
	# Finished tutorial lessons are saved only in a normal run.
	if not scripted and not TutorialProgress.scripted_main_loop():
		TutorialProgress.enable_persistence()
	# The boot splashes on a normal launch only; the music starts with the menu after them.
	var splash := SplashScreens.wanted(args, TutorialProgress.scripted_main_loop())
	if not splash:
		Music.start()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if CALM_FLAG in args:
		# Dev only: evidence runs of the reduced-motion (static) states. Not saved.
		UIStyle.load_settings()
		UIStyle.reduce_motion = true
	var hooks := _dev_hooks()
	if hooks != null:
		# Dev only: `--debug-margins`, the 12 px content-floor overlay over every screen.
		var overlay := hooks.call("overlay_for", args) as Node
		if overlay != null:
			get_tree().root.add_child.call_deferred(overlay)
	if not ("--no-steam" in args):
		SteamBridge.init()
		if SteamBridge.available():
			SteamBridge.steam().join_requested.connect(_lobby.on_invite_accepted)
	# After Steam, so the statistics key (salted Steam-ID hash) is known from the first record.
	Telemetry.boot(self)   # background statistics; silent, never blocks (docs/telemetry)
	_parse_cmdline()
	var launch_lobby := SteamBridge.launch_lobby()
	if launch_lobby != 0 and SteamBridge.available():
		_auto_started = true
		call_deferred("join_steam_lobby", launch_lobby)
	if not _auto_started:
		if splash:
			_show_splashes()
		else:
			show_menu()


## Command-line hooks for automated runs and screenshots:
##   -- --bot [--seed=N] [--draft] [--bo=5]
##   -- --host=PORT / --join=HOST:PORT   (a series straight on an ENet port, no lobby)
##   -- --calm / --debug-margins   (reduced motion; the margin overlay)
##   -- --net-shots= / --f02-shots=<dir>   (dev drivers of src/dev: nothing in an export)
## Any argument holding "shots" marks a scripted run (_scripted).
func _parse_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	var cfg := opts.duplicate(true)
	for a in args:
		if a.begins_with("--seed="):
			cfg["seed"] = int(_flag_value(a))
		elif a == "--draft":
			cfg["deck_mode"] = "draft"
		elif a.begins_with("--bo="):
			cfg["best_of"] = int(_flag_value(a))
	if _scripted(args):
		# Scripted screenshot runs must never create or show the player's real saves.
		SeriesStore.DIR = DEV_SAVES_DIR
		PlayerProgress.persist = false   # nor flip the real "has played" flag
	var hooks := _dev_hooks()
	for a in args:
		if hooks != null:
			var driver := hooks.call("driver_for", a) as Dictionary
			if not driver.is_empty():
				_run_driver(String(driver["script"]), String(driver["dir"]))
				return
		if a == "--bot":
			_auto_started = true
			call_deferred("_start_bot", cfg)
		elif a.begins_with("--host="):
			_auto_started = true
			call_deferred("_start_lan_host", int(_flag_value(a)), cfg)
		elif a.begins_with("--join="):
			_auto_started = true
			var hp := _flag_value(a).split(":")
			call_deferred("_start_lan_join", hp[0], int(hp[1]))


## True for a screenshot or driver run (RunMode): it keeps its own window and writes only development saves.
static func _scripted(args: PackedStringArray) -> bool:
	return RunMode.kind_of(PackedStringArray(), args) == RunMode.Kind.SHOTS


## The value of a `--name=value` argument (everything after the first "=").
func _flag_value(arg: String) -> String:
	return arg.split("=", true, 1)[1]


## The dev hooks script (src/dev/dev_drivers.gd), or null when this build has no src/dev.
func _dev_hooks() -> GDScript:
	return load(DEV_HOOKS) as GDScript if ResourceLoader.exists(DEV_HOOKS) else null


## Adds the dev driver script at `path` as a child and runs it (deferred) with output `dir`.
func _run_driver(path: String, dir: String) -> void:
	_auto_started = true
	var driver: Node = load(path).new()
	add_child(driver)
	driver.call_deferred("run", self, dir)


## The window's close button behaves like the in-game "Quit to desktop": a live series asks
## first and is forfeited; anywhere else the game simply quits.
func _notification(what: int) -> void:
	# While the window is in the background (unfocused or minimised) render at most
	# BACKGROUND_FPS; the normal cap comes back with focus. Timers and the network keep running.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not _backgrounded:
			_backgrounded = true
			_foreground_max_fps = Engine.max_fps
			Engine.max_fps = BACKGROUND_FPS
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _backgrounded:
			_backgrounded = false
			Engine.max_fps = _foreground_max_fps
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_to_desktop()


const QUIT_TITLE := "Quit to desktop?"
var _quit_dialog: ConfirmDialog


## Quit to desktop from a menu screen's menu (MenuCog) and the window's close button. It always asks first: a live series
## asks its own forfeit / save question on the game screen; anywhere else a Quit / Cancel confirm. A second close request
## while the confirm is up quits. `on_quit` runs before the game quits (the campaign map saves its run).
func quit_to_desktop(on_quit: Callable = Callable()) -> void:
	if screen != null and is_instance_valid(screen) and screen.has_live_series():
		screen.leave.ask(true)
		return
	var go_state := func() -> void:
		if on_quit.is_valid():
			on_quit.call()
		get_tree().quit()
	if _quit_dialog != null and is_instance_valid(_quit_dialog):
		go_state.call()
		return
	_quit_dialog = ConfirmDialog.open(self, QUIT_TITLE, "", "Quit", go_state, "Cancel", "Quit", "danger")


## Main menu from a menu screen's menu (MenuCog.return_to_menu, after the screen's own unsaved-work guard): the way that
## screen's own way back reaches the main menu. Over a game screen (the lobby's deck builder) the in-game menu's Main menu
## (its save / forfeit question when there is a series to keep); the campaign map's Main menu (the run is saved); the main
## menu's pages go to its front page; any other screen as its Back does.
func return_to_menu() -> void:
	if screen != null and is_instance_valid(screen):
		screen.leave.ask(false)
	elif menu is MainMenu:
		(menu as MainMenu).pick(String(MenuCog.MAIN_MENU_ITEM[1]))
	elif menu is CampaignMapScreen:
		(menu as CampaignMapScreen).leave_requested.emit()
	else:
		go(show_menu, true)


## Quitting: let go of what the Steam bridge holds before the engine tears down (see SteamBridge.shutdown).
func _exit_tree() -> void:
	SteamBridge.shutdown()


## Esc in the main menu closes the shown panel or steps back one level.
func _unhandled_input(event: InputEvent) -> void:
	if menu == null or not is_instance_valid(menu) or not (menu is MainMenu):
		return
	if event is InputEventKey and event.pressed and not event.echo and KeyBinds.is_cancel(event):
		(menu as MainMenu).step_back()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- changing screens

## The one way to change screens: fades to black, runs `build` (which builds the next screen, with show_screen or a
## `SessionLauncher.start_*` after clear_screens) and fades back in. Ignored while a change runs; immediate for automated
## runs that have not shown a screen yet. `quick`: the shorter fade of the collection pages and the moves to them.
func go(build: Callable, quick: bool = false) -> void:
	if _fader.busy:
		return
	if _auto_started and menu == null and screen == null:
		build.call()
		return
	_fader.fade(self, build, quick)


## `go` once no change is running, for a step nobody asks for twice (a run moving on, a host starting the series): `go`
## itself would drop it. `still`: func() -> bool, false when the step no longer applies by then.
func go_next(build: Callable, still: Callable = Callable()) -> void:
	while _fader.busy and is_inside_tree():
		await get_tree().process_frame
	if not still.is_valid() or still.call():
		go(build)


## Shows `s` in place of whatever is on screen (no fade: `go` runs this while the screen is black). `keep_net` keeps the
## network session (a lobby that could not start).
func show_screen(s: Control, keep_net: bool = false) -> void:
	clear_screens(keep_net)
	menu = s
	add_child(s)


## Frees the current screen, the play session and any open confirmation. `keep_net` keeps the network session (a lobby
## moving on to its game screen).
func clear_screens(keep_net: bool = false) -> void:
	_close_confirm()
	if _splash != null and is_instance_valid(_splash):
		_splash.queue_free()   # a Steam invite accepted during the splashes goes straight to its lobby
	_splash = null
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	menu = null
	campaign_flow.close_map_over()
	_sessions.clear(keep_net)


# ---------------------------------------------------------------- confirmations

## Asks before leaving the current series (or another destructive step); `on_yes` runs on confirm. The cancel holds the
## focus.
func confirm_leave(title: String, text: String, on_yes: Callable, confirm: String = "Leave and continue",
		cancel: String = "Stay") -> void:
	_close_confirm()
	_confirm_panel = ConfirmDialog.open(self, title, text, confirm, on_yes, cancel, "Leave series", "danger")


func _close_confirm() -> void:
	if _confirm_panel != null and is_instance_valid(_confirm_panel):
		_confirm_panel.queue_free()
	_confirm_panel = null


# ---------------------------------------------------------------- screens

## The boot splashes while they show (null otherwise).
var _splash: SplashScreens


## The boot splashes: Legion, then Team Touch Type, then the main menu fades in from their black (SplashScreens.reveal).
func _show_splashes() -> void:
	clear_screens()
	_splash = SplashScreens.new()
	add_child(_splash)
	_splash.finished.connect(_on_splashes_finished, CONNECT_ONE_SHOT)


func _on_splashes_finished(_skipped: bool) -> void:
	var s := _splash
	_splash = null   # kept out of clear_screens: it covers the menu being built and fades away over it
	show_menu()
	if s != null and is_instance_valid(s):
		move_child(s, -1)
		s.reveal()
	if _quit_dialog != null and is_instance_valid(_quit_dialog):
		move_child(_quit_dialog, -1)   # a Quit confirm opened during the splashes stays over the menu


## Shows the main menu (no fade) and leaves the campaign run being played. `keep_net` keeps the lobby session.
func show_menu(keep_net: bool = false) -> void:
	clear_screens(keep_net)
	campaign_flow.leave()
	Music.set_mode("menu")
	var m := MainMenu.new(options)
	show_screen(m, keep_net)
	m.bot_requested.connect(func(): go(func(): _start_bot(opts.duplicate(true))))
	_lobby.watch(m)
	m.resume_requested.connect(_resume)
	m.decks_requested.connect(func(): go(_show_decks, true))
	m.history_requested.connect(func(): go(_show_history, true))
	m.gem_shop_requested.connect(func(): go(_show_gem_shop, true))
	m.tutorial_requested.connect(func(lesson: int): go(func(): _start_tutorial(lesson)))
	m.campaign_new_requested.connect(campaign_flow.start_new)
	m.campaign_resume_requested.connect(func():
		if not campaign_flow.resume():
			m.status_label.text = "That run could not be read.")


## The Decks page (deck list): Back -> main menu, CARDS tab -> the card list, a deck -> the builder.
func _show_decks() -> void:
	var dl := DeckListScreen.new()
	show_screen(dl)
	dl.closed.connect(func(): go(show_menu, true))
	dl.collection_requested.connect(func(): go(_show_card_list, true))
	dl.open_requested.connect(func(n: String, cards: Array, kind: String): go(func(): _open_deck_builder(n, cards, kind), true))


## The deck builder on deck `deck_name` (`kind` "saved"), an unsaved copy of `cards` ("copy") or a new deck ("new"). Back
## returns to the Decks page; the CARDS tab goes to the card list.
func _open_deck_builder(deck_name: String = "", cards: Array = [], kind: String = "new") -> void:
	var db := DeckBuilder.new()
	show_screen(db)
	match kind:
		"saved":
			if not db.open_saved(deck_name):
				db.new_deck()
		"copy":
			db.start_copy(deck_name, cards)
		_:
			db.new_deck()
	db.closed.connect(func(): go(_show_decks, true))
	db.collection_requested.connect(func(): go(_show_card_list, true))


## The Collection (card list): Back -> main menu, DECKS tab -> the Decks page.
func _show_card_list() -> void:
	var cl := CardListScreen.new()
	show_screen(cl)
	cl.closed.connect(func(): go(show_menu, true))
	cl.decks_requested.connect(func(): go(_show_decks, true))


## The gem shop: Back -> main menu.
func _show_gem_shop() -> void:
	_show_page(GemShopScreen.new())


## The game history page: Back -> main menu.
func _show_history() -> void:
	_show_page(HistoryScreen.new())


func _show_page(p: ScreenPage) -> void:
	show_screen(p)
	p.closed.connect(func(): go(show_menu, true))


func _on_menu_requested() -> void:
	if _sessions.has_active_net():
		confirm_leave("Leave series?", "Leave this online series? Your opponent will be left waiting.", func(): go(show_menu))
		return
	go(show_menu)


## The series result's Try again: back to where the series was set up (LobbyFlow.try_again).
func _on_retry_requested() -> void:
	var mode := String(screen.view.get("mode", "")) if screen != null and is_instance_valid(screen) else ""
	go(func(): _lobby.try_again(mode))


# ---------------------------------------------------------------- sessions

## Dev drivers and the perf probe: a series whose two seats the script drives (SessionLauncher.start_scripted).
func _start_scripted(cfg: Dictionary) -> void:
	clear_screens()
	_sessions.start_scripted(cfg)


func _start_bot(cfg: Dictionary) -> void:
	clear_screens()
	_sessions.start_bot(cfg)


## The guided tutorial at lesson `lesson`; no series is saved.
func _start_tutorial(lesson: int = 0) -> void:
	clear_screens()
	_sessions.start_tutorial(lesson)


## --host: a series on ENet port `port`, straight to its game screen.
func _start_lan_host(port: int, cfg: Dictionary) -> void:
	clear_screens()
	_sessions.start_lan_host(port, cfg)


## --join: the series at `host`:`port`, straight to its game screen.
func _start_lan_join(host: String, port: int) -> void:
	clear_screens()
	_sessions.start_lan_join(host, port)


## Joins Steam lobby `lobby_id` (Steam started the game from an invite), replacing whatever is on screen.
func join_steam_lobby(lobby_id: int) -> void:
	_lobby.join_steam(lobby_id)


## Reopens a saved series: against the bot at once, a multiplayer series in its lobby.
func _resume(id: String, how: String) -> void:
	var m := menu as MainMenu
	var s := SeriesStore.load_series(id)
	if s == null:
		m.status_label.text = "That save could not be read."
		return
	match how:
		"bot": go(func(): _start_bot({"resume": s}))
		"steam", "lan": m.open_resume_lobby(id)
		_: m.status_label.text = "That save can no longer be played."
