class_name LobbyFlow
extends RefCounted
## The way into a game with another player: opens, joins and leaves the lobby behind the Host Game page (Steam friends, the
## local network), hands its state to the page, and moves both players to the game screen when the host starts. Main's; the
## session itself is SessionLauncher's.

## The Host Game page's notice when the game could not be opened on the local network.
const LAN_UNAVAILABLE := "LAN is unavailable"

var _main: Main
var _sessions: SessionLauncher


func _init(main: Main, sessions: SessionLauncher) -> void:
	_main = main
	_sessions = sessions
	sessions.lobby_changed.connect(_on_lobby_changed)
	sessions.lobby_series_started.connect(_on_series_started)


## Listens to what the main menu `m` asks of a lobby.
func watch(m: MainMenu) -> void:
	m.lan_join_requested.connect(join_lan)
	m.host_lan_toggled.connect(_on_lan_toggled)
	m.lobby_opened.connect(_open)
	m.lobby_closed.connect(func(_role: String): _sessions.close_lobby())
	m.series_options_changed.connect(_on_options_changed)
	m.lobby_ready_toggled.connect(func(on: bool):
		if _sessions.has_lobby():
			_sessions.net.set_lobby_ready(on))
	m.steam_host_requested.connect(_start_series)
	m.steam_invite_requested.connect(_sessions.invite)


# ---------------------------------------------------------------- joining

## Joins Steam lobby `lobby_id` (an accepted invite, Steam's "Join Game", the launch argument or Join Game's Join),
## replacing whatever is on screen. The guest sees the host's Host Game page until the host starts the series; then the
## game screen.
func join_steam(lobby_id: int) -> void:
	_join(func(): _sessions.join_lobby_steam(lobby_id))


## Joins the game at `host`:`port` on the local network (Join Game's LAN games), as join_steam does over Steam.
func join_lan(host: String, port: int) -> void:
	_join(func(): _sessions.join_lobby_enet(host, port))


## Shows the Host Game page as a guest and joins through `join` (it creates the guest session).
func _join(join: Callable) -> void:
	_main.show_menu()
	join.call()
	if _sessions.has_lobby():
		_sessions.net.local_seat.status_changed.connect(_show_status)
	_menu().open_guest_lobby()
	push()


## A friend's invite was accepted in the Steam overlay while the game is running.
func on_invite_accepted(lobby: int, _friend: int) -> void:
	var net := _sessions.net
	if net != null and is_instance_valid(net) and net.lobby_id == lobby and lobby != 0:
		return   # already in that lobby (or its series)
	if _sessions.has_active_net():
		_main.confirm_leave("Accept invite?", "Accepting this invite will leave your current series. Continue?",
			join_steam.bind(lobby))
		return
	join_steam(lobby)


# ---------------------------------------------------------------- hosting

## The Host Game page opened as the host: opens the lobby with the page's settings, to Steam friends (while Steam is up) and
## the local network (while its LAN switch is on). One lobby at a time: an open one is kept. With neither, the page shows
## the seat and the start button disabled.
func _open() -> void:
	var m := _menu()
	var options := _main.options
	if not (SteamBridge.available() or options.host_lan):
		if m != null:
			m.set_lobby(LobbyState.from_dict({"role": "host", "steam": false, "lan": false}))
		return
	# The lobby of a saved multiplayer series holds that series.
	var saved_id := m.lobby_resume_id() if m != null else ""
	var resuming := saved_id != ""
	var net := _sessions.net
	if not (_sessions.has_lobby() and net.is_host and net.in_lobby and net.resume_lobby == resuming):
		var cfg := options.series.duplicate(true)
		if resuming:
			var s := SeriesStore.load_series(saved_id)
			if s == null:
				m.open_page("online")
				m.status_label.text = "That save could not be read."
				return
			cfg = {"resume": s}
		_sessions.open_host_lobby(cfg, SteamBridge.available(), options.host_lan)
		_sessions.net.local_seat.status_changed.connect(_show_status)
		if options.host_lan and _sessions.net.lan_session == "":
			_show_status(LAN_UNAVAILABLE)
	push()


## The Host Game page's LAN switch: the open lobby opens to or closes on the local network. Without Steam that is the whole
## lobby.
func _on_lan_toggled(on: bool) -> void:
	if _sessions.has_lobby() and _sessions.net.is_host and (on or SteamBridge.available()):
		_sessions.net.set_lan(on)
		push()
		return
	_sessions.close_lobby()
	_open()


## Best of or the deck mode changed on the Host Game page: the open lobby takes them (friends see them; a ready guest is
## un-readied to confirm a new Best of). A guest's deck mode is their own.
func _on_options_changed() -> void:
	if not _sessions.has_lobby():
		return
	var series := _main.options.series
	if _sessions.net.is_host:
		_sessions.net.set_lobby_config(series)
	else:
		_sessions.net.set_lobby_deck_mode(String(series.get("deck_mode", "")))


## Start duel: starts the series with the lobby's settings and moves both players on. Only with a ready guest; if they left
## during the fade the Host Game page comes back.
func _start_series() -> void:
	if not (_sessions.has_lobby() and _sessions.net.is_host and _sessions.net.lobby_can_start()):
		return
	var saved_id := _menu().lobby_resume_id() if _menu() != null else ""
	_main.go(func():
		_main.clear_screens(true)
		if _sessions.start_lobby_series() == "":
			return
		_main.show_menu(true)
		if saved_id != "":
			_menu().open_resume_lobby(saved_id)
		else:
			_menu().open_page("host"))


## Try again after a series played as `mode` ("bot", "steam", "lan"): the player is back where the series was set up, with
## the same choices. A bot series opens Versus Bot; an online one its lobby on the same session
## (SessionLauncher.back_to_lobby), or a new lobby when the opponent's is gone; without Steam or LAN hosting, the main menu.
func try_again(mode: String) -> void:
	var role := _sessions.back_to_lobby()
	_main.show_menu(role != "")
	var m := _menu()
	m.keep_choices = true
	match role:
		"host":
			m.lobby_role = "host"
			m.open_page("host")   # lobby_opened -> _open keeps the reopened lobby
		"guest":
			m.open_guest_lobby()
			push()
		_:
			if mode == "bot":
				m.open_page("bot")
			elif mode in SeriesStore.ONLINE_MODES and (SteamBridge.available() or _main.options.host_lan):
				m.lobby_role = "host"
				m.open_page("host")
	m.keep_choices = false


# ---------------------------------------------------------------- what the session says

## Guest: the host started the series (or the lobby was a running series all along): the game screen.
func _on_series_started() -> void:
	@warning_ignore("missing_await")   # fire and forget: it moves on once the change running now is over
	_main.go_next(func():
		if _sessions.has_lobby():
			_main.clear_screens(true)
			_sessions.attach_net_screen())


## The lobby changed: the Host Game page shows it; a guest whose host closed the lobby goes back to the Multiplayer page with
## the reason at its foot.
func _on_lobby_changed() -> void:
	if not _sessions.has_lobby():
		return
	if not _sessions.net.is_host and _sessions.net.lobby_closed:
		var m := _menu()
		if m != null and m.page == "host":
			m.open_page("online")   # leaves the lobby (lobby_closed -> close_lobby)
			m.status_label.text = NetSession.LOBBY_CLOSED_MESSAGE
		else:
			_sessions.close_lobby()
		return
	push()


## Hands the lobby session's state to the Host Game page.
func push() -> void:
	if _menu() != null and _sessions.has_lobby():
		_menu().set_lobby(_sessions.net.lobby_state())


## A lobby session's failure ("Could not ...") at the foot of the Host Game page.
func _show_status(text: String) -> void:
	if _sessions.has_lobby() and _menu() != null and text != "":
		_menu().status_label.text = text


func _menu() -> MainMenu:
	return _main.menu as MainMenu
