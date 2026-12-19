extends Control
## Entry scene (res://main.tscn): coordinates the screens. Shows the MainMenu, the deck builder
## and the card list, starts play sessions through the SessionLauncher (bot, campaign, tutorial, Steam
## lobbies, LAN while NetSession.lan_enabled, all through the same SeatClient interface), fades between screens, and handles the
## command line, Steam invites and the window's close button.
##
## Dev drivers (src/dev) and tests reach in through the members kept here: `screen`,
## `local_host`, `menu`, `opts`, `_start_scripted`, `_show_menu`, ...

const DEV_SAVES_DIR := "user://dev_saves"
## The game's full title (2026-11-17). The project name stays "Legion": it names the exported files, the
## macOS app bundle and the save folder, where a colon is not allowed.
const FULL_TITLE := "Legion: Rise of the Order"
## `-- --debug-margins`: the dev-only margin overlay (src/dev/debug_margins.gd), loaded by path so a
## normal run never touches it.
const DEBUG_MARGINS_FLAG := "--debug-margins"
const DEBUG_MARGINS_SCRIPT := "res://src/dev/debug_margins.gd"
## `-- --calm`: reduced motion for a scripted run only (the saved setting is left alone).
const CALM_FLAG := "--calm"
## Frame cap while the window is in the background (F05-04).
const BACKGROUND_FPS := 30
const DECKBUILDER_SHOT_DRIVER := "res://src/dev/deck_builder_shot_driver.gd"
## Seconds Main waits for a new lobby before giving up on the invite dialog (the Open Seat, owner M6).
const INVITE_WAIT := 30.0

## Current non-game screen: the MainMenu, DeckListScreen, DeckBuilder or CardListScreen (null during a game).
var menu: Control
## Steam status line of the main menu (null while no menu is shown).
var status_label: Label
## Choices for the next series, shared with the menu and the session launcher.
var options := SessionOptions.new()

var _sessions: SessionLauncher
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
	_sessions.leave_requested.connect(func(): _go(_show_menu))
	_sessions.retry_requested.connect(_on_retry_requested)
	_sessions.lobby_changed.connect(_on_lobby_changed)
	_sessions.lobby_series_started.connect(_on_lobby_series_started)


func _ready() -> void:
	theme = UIStyle.make_theme()
	UIStyle.apply_aa()
	Sfx.install_button_sounds()   # F25: every button's click, from one place
	CursorSkin.install()   # L22: the gilded cursors (or the system's, per Settings)
	MasteryWatch.prime()   # card mastery tiers as the app starts: only later tier-ups are announced (MasteryNotice)
	get_tree().set_auto_accept_quit(false)   # closing the window is handled in _notification
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title(FULL_TITLE)
	var args := OS.get_cmdline_user_args()
	# Saved window mode (scripted runs keep their own window size).
	if not " ".join(args).contains("shots"):
		UIStyle.apply_window_mode()
	if "--telemetry-status" in args or "--telemetry-status" in OS.get_cmdline_args():
		# Developer check of which label this build records (Legion-playtest-<v> vs Legion-dev-<v>); no UI.
		var c := TelemetryConfig.resolve()
		print("telemetry: environment=%s target=%s enabled=%s" % [c.environment, c.target, c.enabled])
		get_tree().quit()
		return
	# Finished tutorial lessons (review #97) are saved only in a normal run: never from a dev
	# driver, a screenshot run or the test runner.
	if not " ".join(args).contains("shots") and not TutorialProgress.scripted_main_loop():
		TutorialProgress.enable_persistence()
	# The boot splashes (owner, 11 Dec 2026, group L) on a normal launch only; the music starts with the menu after them.
	var splash := SplashScreens.wanted(args, TutorialProgress.scripted_main_loop())
	if not splash:
		Music.start()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if CALM_FLAG in args:
		# Dev only: evidence runs of the reduced-motion (static) states. Not saved.
		UIStyle.load_settings()
		UIStyle.reduce_motion = true
	if DEBUG_MARGINS_FLAG in args:
		# Dev only (design review D5): the 12 px content-floor overlay over every screen.
		get_tree().root.add_child.call_deferred(load(DEBUG_MARGINS_SCRIPT).new())
	if not ("--no-steam" in args):
		SteamBridge.init()
		if SteamBridge.available():
			SteamBridge.steam().join_requested.connect(_on_steam_join_requested)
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
			_show_menu()


## Command-line hooks for automated runs and screenshots:
##   -- --bot [--seed=N] [--draft] [--bo=5]
##   -- --host=PORT / --join=HOST:PORT   (LAN dev transport; ignored while NetSession.lan_enabled is false)
##   -- --shots= / --net-shots= / --bot-shots= / --f02-shots= / --duelctl-shots= / --deckbuilder-shots=<dir>
func _parse_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	var cfg := opts.duplicate(true)
	for a in args:
		if a.begins_with("--seed="):
			cfg["seed"] = int(a.split("=")[1])
		elif a == "--draft":
			cfg["deck_mode"] = "draft"
		elif a.begins_with("--bo="):
			cfg["best_of"] = int(a.split("=")[1])
		if a.ends_with("shots") or a.contains("shots="):
			# Scripted screenshot runs must never create or show the player's real saves.
			SeriesStore.DIR = DEV_SAVES_DIR
			PlayerProgress.persist = false   # nor flip the real "has played" flag (F04-09)
	for a in args:
		if a.begins_with("--net-shots="):
			_run_driver("res://src/dev/net_shot_driver.gd", a.split("=")[1])
			return
		if a.begins_with("--deckbuilder-shots="):
			_run_driver(DECKBUILDER_SHOT_DRIVER, a.split("=", true, 1)[1])
			return
		if a.begins_with("--bot-shots="):
			_run_driver("res://src/dev/bot_driver.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--duelui-shots="):
			_run_driver("res://src/dev/duel_ui_release_driver.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--duelctl-shots="):
			_run_driver("res://src/dev/duel_controls_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--transform-shots="):   # owner report 7 Dec 2026: Transform prompts
			_run_driver("res://src/dev/transform_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--carddb1117-shots="):   # card database update of 17 Nov 2026
			_run_driver("res://src/dev/card_db_1117_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--carddb1110-shots="):   # card database update of 10 Nov 2026
			_run_driver("res://src/dev/card_db_1110_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--nbatcha-shots="):   # owner feedback 16 Nov, items A1-A8
			_run_driver("res://src/dev/n_batch_a_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--rewardsv2-shots="):   # rewards v2, card upgrades, draft bonus card (24 Nov)
			_run_driver("res://src/dev/rewards_v2_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--dec02-perf="):   # owner playtest 2 Dec: CardBrowser filter timings
			_run_driver("res://src/dev/dec02_browser_perf.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--dec02-shots="):   # owner playtest 2 Dec: transform-only cards, rewards modal
			_run_driver("res://src/dev/dec02_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--appendix-shots="):   # owner feedback 9 Dec 2026: appendix design, Shield badge and FX
			_run_driver("res://src/dev/appendix_shield_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--pbatchb-shots="):   # owner feedback 18 Nov, items B1-B9
			_run_driver("res://src/dev/p_batch_b_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--nbatchb-shots="):   # owner feedback 16 Nov, items B1-B9
			_run_driver("res://src/dev/n_batch_b_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--linteract-shots="):   # L batch: sacrifice mode, Cancel, arrow, notice, selection
			_run_driver("res://src/dev/l_interaction_shots.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--f02-shots="):
			_run_driver("res://src/dev/f02_driver.gd", a.split("=", true, 1)[1])
			return
		if a.begins_with("--shots="):
			_run_driver("res://src/dev/shot_driver.gd", a.split("=")[1])
			return
		if a == "--bot":
			_auto_started = true
			call_deferred("_start_bot", cfg)
		elif a.begins_with("--host=") and NetSession.lan_enabled:
			_auto_started = true
			call_deferred("_start_lan_host", int(a.split("=")[1]), cfg)
		elif a.begins_with("--join=") and NetSession.lan_enabled:
			_auto_started = true
			var hp := a.split("=")[1].split(":")
			call_deferred("_start_lan_join", hp[0], int(hp[1]))


## Adds the dev driver script at `path` as a child and runs it (deferred) with output `dir`.
func _run_driver(path: String, dir: String) -> void:
	_auto_started = true
	var driver: Node = load(path).new()
	add_child(driver)
	driver.call_deferred("run", self, dir)


## The window's close button behaves like the in-game "Quit to desktop": a live series asks
## first and is forfeited; anywhere else the game simply quits.
func _notification(what: int) -> void:
	# F05-04: while the window is in the background (unfocused or minimised) render at most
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


## Title of the quit confirm (owner, 11 Dec 2026: "you should always ask to quit").
const QUIT_TITLE := "Quit to desktop?"
var _quit_dialog: ConfirmDialog


## Quit to desktop from a menu screen's menu (owner, 11 Dec 2026, #4; MenuCog) and the window's close button. It always
## asks first (owner, 11 Dec 2026: "you should always ask to quit"): a live series asks its own forfeit / save question
## on the game screen; anywhere else a Quit / Cancel confirm. A second close request while the confirm is up quits.
## `on_quit` runs before the game quits (the campaign map saves its run).
func quit_to_desktop(on_quit: Callable = Callable()) -> void:
	if screen != null and is_instance_valid(screen) and screen.has_live_series():
		screen.menu.confirm_forfeit(true)
		return
	var go := func() -> void:
		if on_quit.is_valid():
			on_quit.call()
		get_tree().quit()
	if _quit_dialog != null and is_instance_valid(_quit_dialog):
		go.call()
		return
	_quit_dialog = ConfirmDialog.open(self, QUIT_TITLE, "", "Quit", go, "Cancel", "Quit", "danger")


## Main menu from a menu screen's menu (owner, 11 Dec 2026, group N; MenuCog.return_to_menu, after the screen's own
## unsaved-work guard): the way that screen's own way back reaches the main menu. Over a game screen (the lobby's deck
## builder) the in-game menu's Main menu (its save / forfeit question when there is a series to keep); the campaign
## map's Main menu (the run is saved); the main menu's pages go to its front page; any other screen as its Back does.
func return_to_menu() -> void:
	if screen != null and is_instance_valid(screen):
		screen.menu.confirm_forfeit(false)
	elif menu is MainMenu:
		(menu as MainMenu).pick(String(MenuCog.MAIN_MENU_ITEM[1]))
	elif menu is CampaignMapScreen:
		(menu as CampaignMapScreen).leave_requested.emit()
	else:
		_go(_show_menu, true)


## Quitting: let go of what the Steam bridge holds before the engine tears down (see SteamBridge.shutdown).
func _exit_tree() -> void:
	_bank_campaign()   # owner, 10 Dec 2026: quitting mid-run still pays the run's gems so far
	SteamBridge.shutdown()


## Esc in the main menu closes the shown panel or steps back one level.
func _unhandled_input(event: InputEvent) -> void:
	if menu == null or not is_instance_valid(menu) or not (menu is MainMenu):
		return
	if event is InputEventKey and event.pressed and not event.echo and KeyBinds.is_cancel(event):
		(menu as MainMenu).step_back()
		get_viewport().set_input_as_handled()


## Frees the current screen, the play session and any open confirmation. `keep_net` keeps the network
## session (a lobby moving on to its game screen).
func _clear_screens(keep_net: bool = false) -> void:
	_close_confirm()
	if _splash != null and is_instance_valid(_splash):
		_splash.queue_free()   # a Steam invite accepted during the splashes goes straight to its lobby
	_splash = null
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	menu = null
	status_label = null
	# The run's map opened from a draft or the rewards (_peek_map) covers the window: it goes with the screens (18 Dec 2026:
	# a Steam invite accepted while it showed left it on top of the lobby).
	var peek := find_child("CampaignMapPeek", false, false)
	if peek != null:
		remove_child(peek)
		peek.queue_free()
	_sessions.clear(keep_net)


## Fades to black, runs `fn` (which builds the next screen) and fades back in. Ignored while a
## fade runs; immediate for scripted runs that have not shown a screen yet. `quick`: the collection's
## shorter fade (owner, 9 Dec 2026, batch 4: Decks, Cards, the deck builder and the menu moves to them).
func _go(fn: Callable, quick: bool = false) -> void:
	if _fader.busy:
		return
	if _auto_started and menu == null and screen == null:
		fn.call()
		return
	_fader.fade(self, fn, quick)


# ---------------------------------------------------------------- confirmations

## Asks before leaving the current series (or another destructive step); `on_yes` runs on confirm.
## `style` is the confirm's button family: "danger" (the default: leaving or deleting a series
## cannot be undone, so the cancel holds the focus) or "primary".
func _confirm_leave(title: String, text: String, on_yes: Callable, confirm: String = "Leave and continue",
		cancel: String = "Stay", style: String = "danger") -> void:
	_close_confirm()
	_confirm_panel = ConfirmDialog.open(self, title, text, confirm, on_yes, cancel, "Leave series", style)


func _close_confirm() -> void:
	if _confirm_panel != null and is_instance_valid(_confirm_panel):
		_confirm_panel.queue_free()
	_confirm_panel = null


# ---------------------------------------------------------------- screens

## The boot splashes while they show (null otherwise).
var _splash: SplashScreens


## The boot splashes (owner, 11 Dec 2026, group L): Legion, then Team Touch Type, then the main menu fades in from their
## black (SplashScreens.reveal).
func _show_splashes() -> void:
	_clear_screens()
	_splash = SplashScreens.new()
	add_child(_splash)
	_splash.finished.connect(_on_splashes_finished, CONNECT_ONE_SHOT)


func _on_splashes_finished(_skipped: bool) -> void:
	var s := _splash
	_splash = null   # kept out of _clear_screens: it covers the menu being built and fades away over it
	_show_menu()
	if s != null and is_instance_valid(s):
		move_child(s, -1)
		s.reveal()
	if _quit_dialog != null and is_instance_valid(_quit_dialog):
		move_child(_quit_dialog, -1)   # a Quit confirm opened during the splashes stays over the menu


## Shows the main menu (no fade). `keep_net` keeps the lobby session (a lobby that could not start).
func _show_menu(keep_net: bool = false) -> void:
	_clear_screens(keep_net)
	# Leaving to the menu drops the run being played (it is saved at its last checkpoint), so a fight's pending end
	# (the Defeat page after its hold) cannot show later over the menu or a new run. Its gems so far are banked first
	# (owner, 10 Dec 2026).
	_bank_campaign()
	campaign = null
	Music.set_mode("menu")
	var m := MainMenu.new(options)
	menu = m
	add_child(m)
	status_label = m.status_label
	m.bot_requested.connect(func(): _go(func(): _start_bot(opts.duplicate(true))))
	m.lan_host_requested.connect(func(port: int): _go(func(): _start_lan_host(port, opts.duplicate(true))))
	m.lan_join_requested.connect(func(host: String, port: int): _go(func(): _start_lan_join(host, port)))
	# The Host Game screen's lobby (owner, 6 Dec 2026): open while the screen shows, started by Start battle.
	m.lobby_opened.connect(_open_host_lobby)
	m.lobby_closed.connect(func(_role: String): _sessions.close_lobby())
	m.series_options_changed.connect(_lobby_config_changed)
	m.lobby_ready_toggled.connect(func(on: bool):
		if _sessions.has_lobby():
			net.set_lobby_ready(on))
	m.steam_host_requested.connect(_start_lobby_series)
	m.steam_invite_requested.connect(_invite_to_lobby)
	m.resume_requested.connect(_resume)
	# A saved series abandoned from Saved games (owner, 11 Dec 2026, #15): the menu asked "Abandon series?" and dropped
	# the save itself, keeping the list open (MainMenu.abandon_series).
	m.decks_requested.connect(func(): _go(_show_decks, true))
	m.deck_builder_requested.connect(func(): _go(_show_deck_builder, true))
	m.card_list_requested.connect(func(): _go(_show_card_list, true))
	m.history_requested.connect(func(): _go(_show_history, true))
	m.gem_shop_requested.connect(func(): _go(_show_gem_shop, true))
	m.tutorial_requested.connect(func(lesson: int): _go(func(): _start_tutorial(lesson)))
	m.campaign_new_requested.connect(_new_campaign)
	m.campaign_resume_requested.connect(func():
		var run := CampaignRun.load_saved()
		if run == null:
			status_label.text = "That run could not be read."
			return
		# A run left in its draft opens on the map too, its Draft node waiting (owner, 10 Dec 2026).
		_go(func(): _show_campaign_map(run)))


## The main menu's deck builder entry (Gilt redesign, owner 5 Dec 2026: Decks = the deck list page,
## clicking a deck opens the builder): the Decks page. The menu's Decks item (owner M4) opens it too.
func _show_deck_builder() -> void:
	_show_decks()


## The Decks page (deck list): Back -> main menu, COLLECTION tab -> the card list, a deck -> the builder.
func _show_decks() -> void:
	_clear_screens()
	var dl := DeckListScreen.new()
	menu = dl
	add_child(dl)
	dl.closed.connect(func(): _go(_show_menu, true))
	dl.collection_requested.connect(func(): _go(_show_card_list, true))
	dl.open_requested.connect(func(n: String, cards: Array, kind: String): _go(func(): _open_deck_builder(n, cards, kind), true))


## The deck builder on deck `deck_name` (`kind` "saved"), an unsaved copy of `cards` ("copy") or a new
## deck ("new"). Back returns to the Decks page; the COLLECTION tab goes to the card list.
func _open_deck_builder(deck_name: String = "", cards: Array = [], kind: String = "new") -> void:
	_clear_screens()
	var db := DeckBuilder.new()
	menu = db
	add_child(db)
	match kind:
		"saved":
			if not db.open_saved(deck_name):
				db.new_deck()
		"copy":
			db.start_copy(deck_name, cards)
		_:
			db.new_deck()
	db.closed.connect(func(): _go(_show_decks, true))
	db.collection_requested.connect(func(): _go(_show_card_list, true))


## The Collection (card list): Back -> main menu, DECKS tab -> the Decks page.
func _show_card_list() -> void:
	_clear_screens()
	var cl := CardListScreen.new()
	menu = cl
	add_child(cl)
	cl.closed.connect(func(): _go(_show_menu, true))
	cl.decks_requested.connect(func(): _go(_show_decks, true))


## The gem shop (owner, 10 Dec 2026, batch b, #35): Back -> main menu.
func _show_gem_shop() -> void:
	_clear_screens()
	var gs := GemShopScreen.new()
	menu = gs
	add_child(gs)
	gs.closed.connect(func(): _go(_show_menu, true))


## The game history page (owner, 10 Dec 2026 b, #13; the profile chooser's History): Back -> main menu.
func _show_history() -> void:
	_clear_screens()
	var hs := HistoryScreen.new()
	menu = hs
	add_child(hs)
	hs.closed.connect(func(): _go(_show_menu, true))


func _on_menu_requested() -> void:
	if _sessions.has_active_net():
		_confirm_leave("Leave series?", "Leave this online series? Your opponent will be left waiting.", func(): _go(_show_menu))
		return
	_go(_show_menu)


## The series result's Try again (owner, 14 Dec 2026, #18: "puts you back into the lobby, this should apply to multiplayer
## and verses bot"), the choices of the series kept (MainMenu.keep_choices: Best of, the deck or draft, the bot's deck):
## a bot series opens the Versus Bot page; an online series its lobby on the same session (SessionLauncher.back_to_lobby:
## the host's lobby reopened with the opponent still seated, or the guest waiting in the host's lobby). When the lobby
## is gone (the host left) the player hosts a new one; without Steam, the main menu.
func _on_retry_requested() -> void:
	var mode := String(screen.view.get("mode", "")) if screen != null and is_instance_valid(screen) else ""
	_go(func():
		var role := _sessions.back_to_lobby()
		_show_menu(role != "")
		var m := menu as MainMenu
		if m == null:
			return
		m.keep_choices = true
		match role:
			"host":
				m.lobby_role = "host"
				m.open_page("host")   # lobby_opened -> _open_host_lobby keeps the reopened lobby
			"guest":
				m.open_guest_lobby()
				_push_lobby()
			_:
				if mode == "bot":
					m.open_page("bot")
				elif mode == "steam" and SteamBridge.available():
					m.lobby_role = "host"
					m.open_page("host")   # the opponent's lobby is gone: a new one, to invite them again
		m.keep_choices = false)


# ---------------------------------------------------------------- sessions

## Dev drivers and the perf probe: a series whose two seats the script drives (SessionLauncher.start_scripted).
func _start_scripted(cfg: Dictionary) -> void:
	_clear_screens()
	_sessions.start_scripted(cfg)


func _start_bot(cfg: Dictionary) -> void:
	_clear_screens()
	_sessions.start_bot(cfg)


# ---------------------------------------------------------------- campaign (owner, 8 Dec 2026)

## Seconds the field stays after the victory / defeat presentation of the fight that ends a run, before the run's end
## (owner, 9 Dec 2026, batch 4: "the campaign defeat page shows up too quickly after the defeat animation ... it should
## wait for a few seconds"; later the same day: "appears a touch too late ... reduced by a second and a half or so,
## basically as soon as the duel victory animation completes"). The presentation itself (FxGameEnd) is waited for first.
const CAMPAIGN_END_PAUSE := 1.0
## The longest wait for that presentation (its own safety net releases it after 8 s and a little more).
const CAMPAIGN_END_FX_MAX := 12.0
## The longest wait for that presentation to start once the fight's Series has ended.
const CAMPAIGN_END_FX_START := 0.5
## Seconds between a room's end (the draft's deck confirmed, the rewards finished) and the fade to the map.
const CAMPAIGN_NEXT_DELAY := 0.3
## The campaign run being played (null outside the campaign).
var campaign: CampaignRun


## A new run from seed code `code` ("" = random); a saved run is abandoned first, after asking. The run opens on its
## map (owner, 10 Dec 2026: "When you start a campaign you should go to the map before the draft"), saved, standing on
## its Draft node.
func _new_campaign(code: String) -> void:
	var start := func(): _go(func(): _show_campaign_map(CampaignRun.create(code)))
	if CampaignRun.has_saved():
		_confirm_leave("Abandon campaign?", "", func():
			CampaignRun.abandon_saved()   # the abandoned run's gems are still paid (owner, 10 Dec 2026)
			start.call(), "Abandon", "Keep run")
		return
	start.call()


## The run's opening draft (a Series that ends when the deck is confirmed), from the map's Draft node; then the map.
## Its page's map icon shows the map read-only (owner, 10 Dec 2026), with a Draft button back.
func _campaign_draft(run: CampaignRun) -> void:
	_clear_screens()
	campaign = run
	# Saved before a card is picked (owner, 9 Dec 2026): leaving the draft keeps the run, and its seed gives the same
	# offers again, so a draft cannot be re-rolled by leaving.
	run.state = "draft"
	run.save()
	var s := _sessions.start_campaign_room(run.series_config("draft"))
	_watch_room(run, s)
	if screen != null:
		screen.view_map_requested.connect(func(): _peek_map(run, s))


## The map of `run` (saved first: every visit to the map is a checkpoint).
func _show_campaign_map(run: CampaignRun) -> void:
	_clear_screens()
	campaign = run
	Music.set_mode("menu")
	# A run still without a deck waits on its Draft node (owner, 10 Dec 2026); one with a deck is on the map.
	run.state = "map" if run.state == "draft" and not run.deck.is_empty() else run.state
	run.current = -1
	run.save()
	var m := CampaignMapScreen.new(run)
	menu = m
	add_child(m)
	m.draft_chosen.connect(func(): _go(func(): _campaign_draft(run)))
	m.room_chosen.connect(func(id: int): _enter_room(run, id))
	m.leave_requested.connect(func(): _go(_show_menu))
	# Quit (owner, 9 Dec 2026, batch 4): the run is saved, then the game quits, as the main menu's Quit.
	m.quit_requested.connect(func(): quit_to_desktop(func(): run.save()))
	m.abandon_requested.connect(func(): _confirm_leave("Abandon campaign?", "", func():
		run.bank_gems()   # the abandoned run's gems are still paid (owner, 10 Dec 2026)
		RunHistory.record_campaign(run, "abandoned")
		CampaignRun.delete_save()
		campaign = null
		_go(_show_menu), "Abandon", "Keep run"))


## Enters room `id` from the map: a ? room pays at once (Reward unlocked), a fight or a rest starts its Series.
func _enter_room(run: CampaignRun, id: int) -> void:
	if not run.enter(id):
		return
	var kind := String(run.room(id)["kind"])
	if kind == "unknown":
		var paid := run.finish_unknown()
		run.save()
		_go(func(): _show_campaign_event(CampaignEventScreen.reward_unlocked(paid), func(): _go(func(): _show_campaign_map(run))))
		return
	# An elite or the boss first shows its intro (owner, 10 Dec 2026 b, #7: CampaignIntroScreen), then the fight.
	if CampaignIntro.shows(kind):
		_go(func(): _show_campaign_intro(run, id))
		return
	_go(func(): _campaign_room(run, id, "rest" if kind == "rest" else "combat"))


## The intro of elite or boss room `id` (CampaignIntro.for_room): the opponent's cutout and line, then (by itself, or
## at once on Skip) the fight.
func _show_campaign_intro(run: CampaignRun, id: int) -> void:
	_clear_screens()
	campaign = run
	var page := CampaignIntroScreen.new(CampaignIntro.for_room(run, id))
	menu = page
	add_child(page)
	page.finished.connect(func(_skipped: bool): _go_when_free(run, func(): _campaign_room(run, id, "combat")), CONNECT_ONE_SHOT)


func _campaign_room(run: CampaignRun, id: int, kind: String) -> void:
	_clear_screens()
	var s := _sessions.start_campaign_room(run.series_config(kind, id))
	_watch_room(run, s)
	if screen != null:
		screen.view_map_requested.connect(func(): _peek_map(run, s))


## The rewards' View map (owner, 9 Dec 2026, batch 4; the opening draft's too, owner 10 Dec 2026): the run's map over
## the room, read-only (CampaignMapScreen.peek) with the room's live HP and gold; its Rewards (or Draft) button, or Esc,
## closes it and shows the room again.
func _peek_map(run: CampaignRun, s: Series) -> void:
	if screen == null or find_child("CampaignMapPeek", false, false) != null:
		return
	# A copy of the run standing on the room being played (the next floor's rooms ahead), so the real run is never
	# changed by the view. During the opening draft the copy stays in its draft (the first floor locked).
	var view := CampaignRun.from_save(run.to_save())
	var drafting := run.drafting()
	view.state = "draft" if drafting else "map"
	if run.current != -1:
		view.position = run.current
		if not (run.current in view.visited):
			view.visited.append(run.current)
	view.just_done = -1
	if drafting:
		# The cards drafted so far, as the draft page's own deck button lists them (owner, 18 Dec 2026, #4).
		view.deck = screen.overlays.draft_ids()
	elif not (s.decks[0] as Array).is_empty():
		# The top bar's deck (owner, 10 Dec 2026) shows the room's live deck, what the rewards have changed so far.
		view.deck = (s.decks[0] as Array).duplicate()
		view.upgrades = (s.deck_upgrades[0] as Array).duplicate(true)
	var m := CampaignMapScreen.new(view)
	m.name = "CampaignMapPeek"
	m.peek = true
	m.peek_back = "draft" if drafting else "rewards"
	m.open_room = run.current   # its rewards are still being picked (owner, 18 Dec 2026, #11 / #12)
	m.peek_hp = s.campaign_hp
	m.peek_gold = s.campaign_gold
	add_child(m)
	var gs := screen
	gs.visible = false
	m.peek_closed.connect(func():
		if is_instance_valid(gs):
			gs.visible = true
		m.queue_free())


## Waits for room Series `s` to end, then takes its result into the run (saved) and goes on: to the map, or to the
## end of the run. A fight that ends the run (lost, or the boss beaten) first lets its victory / defeat presentation
## play out and the field stay CAMPAIGN_END_PAUSE (owner, 9 Dec 2026, batch 4); a room done from its rewards and the
## opening draft go on after CAMPAIGN_NEXT_DELAY. Leaving meanwhile (the run no longer current) moves nothing on; a
## run that had ended still pays its gems.
func _watch_room(run: CampaignRun, s: Series) -> void:
	var handled := [false]
	var check := func():
		if handled[0] or s.stage != Series.STAGE_OVER or campaign != run:
			return
		handled[0] = true
		run.finish_series(s)
		run.save()
		if run.state in ["won", "lost"]:
			RunHistory.record_campaign(run)   # the game history (owner, 10 Dec 2026 b, #13)
			await _campaign_end_pause()
			if campaign != run:
				_bank_run_gems(run)
				return
			_end_run(run)
			return
		await get_tree().create_timer(CAMPAIGN_NEXT_DELAY).timeout
		if campaign == run:
			_go_when_free(run, func(): _show_campaign_map(run))
	s.changed.connect(check)
	s.checkpoint.connect(check)


## `_go(fn)` for run `run` once no fade is running (a fade still running would swallow it: _go ignores calls while
## busy), so a step of the campaign's own flow is never lost; dropped when the run is no longer the one being played
## by then (the player left it meanwhile).
func _go_when_free(run: CampaignRun, fn: Callable) -> void:
	while _fader.busy and is_inside_tree():
		await get_tree().process_frame
	if campaign == run:
		_go(fn)


## Waits for the game screen's victory / defeat presentation to finish (at most CAMPAIGN_END_FX_MAX seconds), then
## CAMPAIGN_END_PAUSE more.
func _campaign_end_pause() -> void:
	var until := Time.get_ticks_msec() + int(CAMPAIGN_END_FX_MAX * 1000.0)
	# The view that ended the game reaches the screen and its presentation starts (a frame or so).
	var start_by := Time.get_ticks_msec() + int(CAMPAIGN_END_FX_START * 1000.0)
	while screen != null and is_instance_valid(screen) and not screen.game_ending() and Time.get_ticks_msec() < start_by:
		await get_tree().process_frame
	while screen != null and is_instance_valid(screen) and screen.game_ending() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await get_tree().create_timer(CAMPAIGN_END_PAUSE).timeout


## The end of run `run` (won or lost): the post-game gem screen when it earned any (owner, 9 Dec 2026, batch 4: shown
## before the Victory / Defeat page; a lost run keeps its gems), then the Victory / Defeat page.
func _end_run(run: CampaignRun) -> void:
	var page := func(): _go_when_free(run, func(): _show_run_over(run))
	if run.owed_gems() > 0 and not run.gems_paid:
		_go_when_free(run, func(): _show_run_gems(run, page))
	else:
		_bank_run_gems(run)
		page.call()


## The post-game gem screen of run `run` (PostGameScreen: it pays the gems on its Claim, or when it is freed unclaimed);
## `next` runs when it is done. Kicker: the floor reached ("FLOOR 7 OF 12", design review 1, M3); "You" vs the last opponent (the boss on
## a win).
func _show_run_gems(run: CampaignRun, next: Callable) -> void:
	_clear_screens()
	run.gems_paid = true
	# What is still owed (gems banked as the player left the run before are not paid again); the screen pays it.
	var owed := run.owed_gems()
	run.gems_banked += owed
	var foe_room := run.current if run.state == "lost" and run.current != -1 else run.position
	var opts := {"won": run.state == "won", "gems": owed,
		"kicker": "FLOOR %d OF %d" % [maxi(1, run.reached_floor()), run.floors()],
		"left": "You", "score": "vs", "right": run.enemy_name(foe_room) if foe_room != -1 else ""}
	var pg := PostGameScreen.open(self, opts)
	menu = pg
	pg.finished.connect(func(): next.call(), CONNECT_ONE_SHOT)


## Pays run `run`'s gems into GemBank once, with no screen (a run left during its end pause).
func _bank_run_gems(run: CampaignRun) -> void:
	if run.state in ["won", "lost"] and not run.gems_paid:
		run.bank_gems()


## Banks the gems of the run being played, if any, as the player leaves it (CampaignRun.bank_gems: nothing twice; a
## run whose end screen took its gems is paid already).
func _bank_campaign() -> void:
	if campaign != null and not campaign.gems_paid:
		campaign.bank_gems()


## The Victory / Defeat page of run `run`: Main menu and Try again (owner, 9 Dec 2026, batch 4: a new run with a new
## random seed; offered after a win too). The new run opens on its map, at its Draft node (owner, 10 Dec 2026).
func _show_run_over(run: CampaignRun) -> void:
	var page := CampaignEventScreen.run_over(run)
	_show_campaign_event(page, func():
		campaign = null
		_go(_show_menu))
	page.retry.connect(func(): _go(func(): _show_campaign_map(CampaignRun.create())))


## A campaign page (a ? room's reward, the end of the run); `next` runs on its button.
func _show_campaign_event(page: CampaignEventScreen, next: Callable) -> void:
	_clear_screens()
	menu = page
	add_child(page)
	page.done.connect(func(): next.call())


## Guided tutorial (F03-15) at lesson `lesson`; no series is saved.
func _start_tutorial(lesson: int = 0) -> void:
	_clear_screens()
	_sessions.start_tutorial(lesson)


func _start_lan_host(port: int, cfg: Dictionary) -> void:
	if not NetSession.lan_enabled:
		return
	_clear_screens()
	_sessions.start_lan_host(port, cfg)


func _start_lan_join(host: String, port: int) -> void:
	if not NetSession.lan_enabled:
		return
	_clear_screens()
	_sessions.start_lan_join(host, port)


## Hosts a Steam lobby with `cfg` (the menu's options when empty) and goes straight to its game screen,
## the series under way (Resume of a saved Steam series; the Host Game screen opens a held lobby
## instead, _open_host_lobby). `invite` also opens Steam's invite dialog as soon as the lobby exists.
func _start_steam_host(cfg: Dictionary = {}, invite: bool = false) -> void:
	if not SteamBridge.available():
		if status_label != null:
			status_label.text = SteamBridge.describe()
		return
	_clear_screens()
	_sessions.start_steam_host(cfg)
	if invite:
		invite_when_hosted(get_tree(), net)


## Opens the invite dialog of `session` (a NetSession, or anything with `lobby_id` and
## `invite_friend()`) once its Steam lobby has been created; gives up after `wait` seconds or when the
## session is gone. Lobby creation is asynchronous, so this polls once per frame of `tree`.
static func invite_when_hosted(tree: SceneTree, session: Object, wait: float = INVITE_WAIT) -> void:
	var until := Time.get_ticks_msec() + int(wait * 1000.0)
	while is_instance_valid(session) and Time.get_ticks_msec() < until:
		if int(session.get("lobby_id")) != 0:
			session.call("invite_friend")
			return
		await tree.process_frame


## Joins Steam lobby `lobby_id` (an accepted invite, Steam's "Join Game", the launch argument or Join
## Game's Join), replacing whatever is on screen. The guest sees the host's Host Game screen (read-only
## settings, the seats, Ready up) until the host starts the series; then the game screen
## (_enter_lobby_game). Before 6 Dec 2026 the guest went straight to an empty field while connecting.
func join_steam_lobby(lobby_id: int) -> void:
	_enter_guest_lobby(func(): _sessions.join_lobby_steam(lobby_id))


## Shows the main menu's Host Game screen as a guest and joins a lobby through `join` (a callable that
## creates the guest session on the launcher).
func _enter_guest_lobby(join: Callable) -> void:
	_show_menu()
	join.call()
	if _sessions.has_lobby():
		net.local_seat.status_changed.connect(_lobby_status)
		# Owner, 10 Dec 2026: the guest brings their own deck or draft, chosen on the lobby screen (batch b, #18: nothing
		# preselected; MainMenu sends it through series_options_changed once picked).
	(menu as MainMenu).open_guest_lobby()
	_push_lobby()


## A friend's invite was accepted in the Steam overlay while the game is running.
func _on_steam_join_requested(lobby: int, _friend: int) -> void:
	if net != null and is_instance_valid(net) and net.lobby_id == lobby and lobby != 0:
		return   # already in that lobby (or its series)
	if _sessions.has_active_net():
		_confirm_leave("Accept invite?", "Accepting this invite will leave your current series. Continue?", func(): join_steam_lobby(lobby))
		return
	join_steam_lobby(lobby)


# ---------------------------------------------------------------- lobby (owner, 6 Dec 2026)

## The Host Game screen opened as the host: opens the friends-only Steam lobby with the screen's settings
## (one lobby at a time: an open one is kept). Without Steam the screen shows the Steam-off state: the
## seat and Start battle disabled (the menu's identity foot already says Steam is off: no second notice).
func _open_host_lobby() -> void:
	if not SteamBridge.available():
		if menu is MainMenu:
			(menu as MainMenu).set_lobby({"role": "host", "steam": false})
		return
	# #53 (owner, 10 Dec 2026 (b)): the lobby of a saved multiplayer series holds that series.
	var rid := (menu as MainMenu).lobby_resume_id() if menu is MainMenu else ""
	var resuming := rid != ""
	if not (_sessions.has_lobby() and net.is_host and net.in_lobby and net.resume_lobby == resuming):
		var cfg := opts.duplicate(true)
		if resuming:
			var s := SeriesStore.load_series(rid)
			if s == null:
				(menu as MainMenu).open_page("online")
				status_label.text = "That save could not be read."
				return
			cfg = {"resume": s}
		_sessions.open_host_lobby(cfg)
		net.local_seat.status_changed.connect(_lobby_status)
	_push_lobby()


## Best of / Decks changed on the Host Game screen: the open lobby takes them (friends see them; a ready
## guest is un-readied to confirm a new Best of). A guest's Decks is their own deck mode (owner, 10 Dec 2026).
func _lobby_config_changed() -> void:
	if not _sessions.has_lobby():
		return
	if net.is_host:
		net.set_lobby_config(opts)
	else:
		net.set_lobby_deck_mode(String(opts.get("deck_mode", "")))


## The Open Seat: Steam's invite dialog for the lobby (once Steam has created it); the host stays here.
func _invite_to_lobby() -> void:
	if _sessions.has_lobby() and net.is_host:
		invite_when_hosted(get_tree(), net)


## Start battle: starts the series with the lobby's settings and moves both players on (deck choice or
## draft). Only with a ready guest; if they left during the fade the Host Game screen comes back.
func _start_lobby_series() -> void:
	if not (_sessions.has_lobby() and net.is_host and net.lobby_can_start()):
		return
	var rid := (menu as MainMenu).lobby_resume_id() if menu is MainMenu else ""
	_go(func():
		_clear_screens(true)
		if _sessions.start_lobby_series() != "":
			_show_menu(true)
			if rid != "":
				(menu as MainMenu).open_resume_lobby(rid)   # #53: the saved series' lobby again
			else:
				(menu as MainMenu).open_page("host"))


## Guest: the host started the series. A fade already running would swallow the move (_go ignores
## calls while busy), so it waits for that fade to end first.
func _on_lobby_series_started() -> void:
	while _fader.busy and is_inside_tree():
		await get_tree().process_frame
	_go(_enter_lobby_game)


## Guest: the host started the series (or the lobby was a running series all along): the game screen.
func _enter_lobby_game() -> void:
	if not _sessions.has_lobby():
		return
	_clear_screens(true)
	_sessions.attach_net_screen()


## The lobby changed: the Host Game screen shows it; a guest whose host closed the lobby goes back to the
## Online page with the reason at its foot.
func _on_lobby_changed() -> void:
	if not _sessions.has_lobby():
		return
	if not net.is_host and net.lobby_closed:
		var m := menu as MainMenu
		if m != null and m.page == "host":
			m.open_page("online")   # leaves the lobby (lobby_closed -> close_lobby)
			m.status_label.text = NetSession.LOBBY_CLOSED_MESSAGE
		else:
			_sessions.close_lobby()
		return
	_push_lobby()


## Hands the lobby session's state to the Host Game screen.
func _push_lobby() -> void:
	if menu is MainMenu and _sessions.has_lobby():
		(menu as MainMenu).set_lobby(net.lobby_state())


## A lobby session's failure ("Could not ...") at the foot of the Host Game screen.
func _lobby_status(text: String) -> void:
	if _sessions.has_lobby() and status_label != null and text != "":
		status_label.text = text


## Reopens a saved series the way it was being played (bot, Steam host; LAN host while NetSession.lan_enabled).
func _resume(id: String, how: String) -> void:
	var s := SeriesStore.load_series(id)
	if s == null:
		status_label.text = "That save could not be read."
		return
	var cfg := {"resume": s}
	match how:
		"bot": _go(func(): _start_bot(cfg))
		"lan" when NetSession.lan_enabled: _go(func(): _start_lan_host(SessionOptions.DEFAULT_LAN_PORT, cfg))
		"steam":
			# #53: a saved multiplayer series reopens its lobby (the menu's Host Game screen, its settings locked).
			if menu is MainMenu:
				(menu as MainMenu).open_resume_lobby(id)
			else:
				_go(func(): _start_steam_host(cfg))
		_: status_label.text = "That save can no longer be played."

