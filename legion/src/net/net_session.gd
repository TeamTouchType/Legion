class_name NetSession
extends Node
## Two-player network session over Godot's high-level multiplayer. How players reach each other is the transports'
## business (src/net/transport): a host opens its game over Steam, the local network or both at once (one CombinedPeer),
## a guest joins over one of them and reconnects over the same one. Seats, spectators and everything below are keyed by
## peer id and never depend on the transport (design/multiplayer-steam-and-lan.md).
##
## Wire: the RPC methods of this class are the protocol. Godot numbers them by name, so adding, removing or renaming one
## stops players of different versions from playing together.
##
## Trust model: the host process is the authority. It owns the Series, validates
## every command and sends each peer only its redacted view. A malicious host can
## see and alter full state; this design does not defend against that (documented).
##
## Continuity: a client disconnect pauses the series (no commands accepted) and the
## host waits indefinitely (P-06). The client reconnects with its session token
## (persisted, so a restarted client can reclaim its seat); the host rebinds the seat
## and resends the current view, including any pending choice. Commands carry a
## per-seat sequence number so a resent command is never applied twice.

##
## Spectators (A2): anyone who connects once seat 1 is taken (or reserved for its player) watches.
## The host keeps them in `spectators`, sends each a spectator view (MatchView.build_spectator) and
## refuses every game command they send. A player may allow a spectator to see their cards; the
## permission lives on the host only and ends when the spectator leaves.
##
## Chat (A1): one shared chat for players and spectators. Clients send plain text to the host,
## which cleans it (NetChat), rate-limits each sender and relays it to everyone. Chat is kept in
## memory only and never reaches telemetry, statistics, saves or the log.
##
## Cursor (A2): a player with an allowed spectator sends their mouse position ~18 Hz (unreliable,
## ordered, normalised board space); the host relays it only to the spectators that player allowed
## and that are watching them. Bandwidth: ~12 B payload + RPC/transport overhead, under 1 KB/s.

signal session_status(text: String)
## A chat entry arrived (or was sent here): {"from", "role": "player" | "spectator" | "system" |
## "notice", "seat", "text", "at": local unix time}.
signal chat_received(entry: Dictionary)
## A watched player's cursor moved (spectators only): seat and normalised board position.
signal cursor_received(seat: int, pos: Vector2)
## The pre-series lobby changed (owner, 6 Dec 2026; see "lobby" below). Host: a guest joined, left or
## (un)readied, the settings changed, or the series started. Guest: the host's lobby view arrived or
## changed, or the host closed the lobby. Read lobby_state() for the details.
signal lobby_changed

##
## Lobby (owner feedback 6 Dec 2026, Host Game screen): a host started with `hold` opens the session at
## once but holds the series. Friends join while the host is still on the Host Game screen and see the
## host's settings read-only, a lobby view (stage LOBBY_STAGE) instead of a series view; the guest presses
## Ready up (`set_lobby_ready`), the host may still change Best of / Decks (`set_lobby_config`, which
## un-readies the guest so they confirm the new settings) and starts with `start_lobby_series` only once
## a guest has joined and is ready. The series is built then, from the settings of that moment. Game
## commands are refused while the lobby holds. A guest leaving frees the seat for anyone; the host
## leaving closes the lobby for the guest (no reconnect: nothing was started).

const HOST_SEAT := 0
const CLIENT_SEAT := 1
## A2: most spectators at once. With the two players that is the Steam lobby size (owner brief:
## "2 players + 6 spectators").
const MAX_SPECTATORS := 6
const LOBBY_MAX_MEMBERS := 2 + MAX_SPECTATORS
## ENet slots: the client, a reconnecting client's second link, and the spectators.
const ENET_MAX_PEERS := 2 + MAX_SPECTATORS
## Player-facing refusal of a spectator's game command.
const SPECTATOR_REFUSED := "Spectators watch the game; they cannot take actions."
const SPECTATORS_FULL := "This game already has the most spectators it allows."
## Commands a player may send about spectators (handled by the session, never by the series).
const SPECTATOR_COMMANDS := ["spectator_allow", "spectator_revoke"]
const RECONNECT_INTERVAL := 2.0
## Host: a local network connection that has not said hello by now is cut, so a silent one cannot hold a place.
const HELLO_SECONDS := 10.0
## The stage of a lobby view (the host holds the series; see the header).
const LOBBY_STAGE := "lobby"
## Player-facing refusal of a game command while the lobby holds the series.
const LOBBY_NOT_STARTED := "The host has not started the series yet."
## Shown to a guest whose host closed the lobby before starting.
const LOBBY_CLOSED_MESSAGE := "The host closed the lobby."
## Placeholder name of the empty client seat.
const WAITING_NAME := "Waiting for opponent"
## Lobby data keys (Steam) carrying the settings friends see.
const LOBBY_BEST_OF_KEY := "best_of"
const LOBBY_DECKS_KEY := "deck_mode"
const MAX_RECONNECT_ATTEMPTS := 150      # ~5 minutes of retries, then report the host as gone
static var SESSION_FILE := RunMode.user_path("user://legion_sessions.cfg", "user://test_legion_sessions.cfg")
## The session file section holding this install's token (the name older local network sessions used).
const IDENTITY := "enet"
const TOKEN_MIN := 16
const TOKEN_MAX := 64
## The largest unpacked view a client accepts (a view is well under 1 MB).
const MAX_VIEW_BYTES := 16 << 20
const VIEW_SIZE_WARNING := 400000        # Steam reliable messages are limited to 512 KB
const MAX_LOG_RESEND := 400              # full log resends are capped to keep views small

var is_host := false
var series: Series
var local_seat: NetSeat
var api: SceneMultiplayer
## Client: the kind() of the transport joined over. Host: SteamTransport.KIND while the game is offered on Steam (so a
## friend can be invited), else LanTransport.KIND.
var transport := ""
var _steam_failed := false   # host: there is no Steam lobby, so the game is a LAN one once that is open
var remote_peer: int = 0        # host: the bound client peer id
var client_token := ""          # host: token the client seat is bound to
var client_steam_id := 0        # host (Steam): SteamID the client seat is bound to
var paused := false
var opponent_ever_joined := false
var last_seq := [0, 0]          # host: last applied command seq per seat
var _guest_log := NetSpectators.LogSent.new()   # host: how much of the log the guest was sent
var _client_log: Array = []     # client: accumulated log for the current game
var _client_log_game := -1
var _seq := 0                   # client: outgoing command counter
var _seq_saved := 0             # client: the counter in the session file
var _token := ""                # client: our session token
var _session_key := ""          # client: the session file section of the token
var _awaiting_view := false     # client: connected but no fresh view yet (sends blocked)
var _reconnect_attempts := 0
var host_gone := false
var steam := SteamTransport.new()
var lan := LanTransport.new()
## Client: the transport joined over (`steam` or `lan`).
var _link: NetTransport
## Host: the one peer over every open transport.
var _peer: CombinedPeer
var _announcer: LanAnnouncer
## Host: this game's random id on the local network ("" while it is not open there). Friends also get it through the
## Steam presence, so a host seen both ways is listed once.
var lan_session := ""
## The Steam lobby (0 without one).
var lobby_id: int:
	get: return steam.lobby_id
	set(v): steam.lobby_id = v
var _reconnect_timer: Timer
var _watchdog: Timer
var _claim_tick: Timer
var _cfg: Dictionary = {}
var _disconnected_at := 0       # host: when the client dropped (msec)
var claim_wait_seconds := 60    # P-02: host may claim the current game after this wait
var _resume_token := ""         # host: seat-1 token from a resumed save
## G01 Save and quit: the host left with the series saved (host: about to leave; client: told so).
var host_suspended := false
## G01: the client left with Save and quit (host side; cleared when the client rejoins).
var opponent_suspended := false
## Host: who watches.
var spectators := NetSpectators.new()
## Client: this session watches (the host said so); it never sends game commands.
var is_spectator := false
## Client: the host's id for this spectator.
var spectator_id := 0
## Chat history of this session (memory only; NetChat.HISTORY entries).
var chat_log: Array = []
var _chat_guard := NetChat.Guard.new()   # host: per sender; client: its own sends
## Q2: the Steam rich presence this session last published ([state, data]; empty: none yet).
var _presence_set: Array = []
## close() ran: this session publishes no more presence (G6).
var _closed := false
## Host: the series is held in the lobby (see the header). Guest: the last view was the host's lobby.
var in_lobby := false
## Host: the guest in the lobby pressed Ready up (reset when they leave or the settings change).
var guest_ready := false
## Guest: the host closed the lobby before starting the series.
var lobby_closed := false
## Host: the guest's own deck mode in the lobby ("starter" | "draft"; owner, 10 Dec 2026: each player picks their own
## deck or draft; "" until the guest chooses: owner, 10 Dec 2026, batch b, #18, nothing is preselected). Reset when
## the guest leaves.
var guest_deck_mode := ""
## Host: the guest's table and card back ({"table", "back"}, Customisation.valid_cosmetics; owner, 10 Dec 2026 b, #33),
## from their _c2s_cosmetics; {} until it arrives. Reset when the guest leaves the lobby.
var guest_cosmetics: Dictionary = {}
## Host: the guest's chosen player icon ("card:<id>", "steam" or ""; CloudProfile.clean_icon), sent with their cosmetics
## (owner, 10 Dec 2026, evening: card icons unlocked by mastery show on the opponent's lobby seat). Reset with them.
var guest_icon := ""
## Guest: this player's deck mode for the lobby ("" until chosen); sent to the host whenever its lobby view differs.
var my_lobby_deck_mode := ""
## Host: the lobby holds a saved series to resume (#53, owner 10 Dec 2026 (b): `series` is the save; its Best of and
## decks are locked, the saved opponent alone can be seated, start_lobby_series carries it on).
var resume_lobby := false
## Guest (owner, 14 Dec 2026, #18): this player pressed Try again on the series result and waits on the lobby screen for
## the host to take the series back to its lobby (`await_lobby`). The host leaving instead closes that wait as a lobby
## would (lobby_closed, lobby_changed), so the guest is never left waiting.
var awaiting_lobby := false

## Player-facing text for a host that saved and left (shown to the client).
const HOST_SAVED_MESSAGE := "Series saved. Join them again when they resume it."
## Player-facing text for a client that saved and left (shown to the host).
const OPPONENT_SAVED_MESSAGE := "Series saved. Wait for them to rejoin, or resume it later."


## Seconds until the host may claim the current game (0 = available now).
func claim_seconds_left() -> int:
	if not paused:
		return claim_wait_seconds
	return maxi(0, claim_wait_seconds - int((Time.get_ticks_msec() - _disconnected_at) / 1000.0))


func _enter_tree() -> void:
	name = "NetSession"
	add_to_group("net_session")
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, get_path())
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_connection_failed)
	api.server_disconnected.connect(_on_server_disconnected)
	local_seat = NetSeat.new()
	local_seat.session = self
	add_child(local_seat)
	_reconnect_timer = Timer.new()
	_reconnect_timer.wait_time = RECONNECT_INTERVAL
	_reconnect_timer.one_shot = true
	_reconnect_timer.timeout.connect(_try_reconnect)
	add_child(_reconnect_timer)
	_watchdog = Timer.new()
	_watchdog.one_shot = true
	_watchdog.timeout.connect(_on_watchdog)
	add_child(_watchdog)
	# Refreshes the host's claim countdown once a second while the opponent is away.
	_claim_tick = Timer.new()
	_claim_tick.wait_time = 1.0
	_claim_tick.timeout.connect(func():
		if not paused:
			_claim_tick.stop()
			return
		_send_view(HOST_SEAT)
		if claim_seconds_left() == 0:
			_claim_tick.stop())
	add_child(_claim_tick)
	_announcer = LanAnnouncer.new()
	add_child(_announcer)
	steam.listening.connect(_on_steam_listening)
	steam.failed.connect(_on_steam_failed)
	steam.client_left.connect(_on_steam_client_left)
	steam.ready_to_connect.connect(_on_lobby_ready)


func _exit_tree() -> void:
	close()


## Ends this session now: presence back to "online", every connection and socket closed, the Steam lobby left (the
## lobby screen's close, leaving, quitting). Safe to call more than once; freeing the node calls it too.
## G6: the presence goes back to "online" only while this session still owns it. The launcher frees a
## finished session at the end of the frame, after the next session may already have published its
## lobby ("hosting"); the old session's "online" then wiped that lobby from the friends' lists.
func close() -> void:
	if not _closed:
		_log("Closing the session (lobby %d)." % lobby_id)
	_closed = true
	StatsObserver.release(series)
	if _seq != _seq_saved and not is_spectator:
		_save_seq()
	if not _presence_set.is_empty():
		SteamBridge.release_session_presence(self)
		_presence_set = ["online", {}]
	if _announcer != null:
		_announcer.stop()
	lan_session = ""
	if api != null and api.multiplayer_peer != null:
		api.multiplayer_peer.close()
		api.multiplayer_peer = null
	_peer = null
	steam.close()
	in_lobby = false
	for t in [_reconnect_timer, _watchdog]:
		if t != null and t.is_inside_tree():
			t.stop()


## P batch: true once the series has a final result (host: its Series; client: the last view).
## A disconnect then pauses nothing and starts no reconnect.
func series_over() -> bool:
	if is_host:
		return series != null and series.stage == Series.STAGE_OVER
	return not local_seat.last_view.is_empty() and String(local_seat.last_view.get("stage", "")) == Series.STAGE_OVER


## True while this session is part of a live series (used to confirm before leaving).
func is_active() -> bool:
	if in_lobby or lobby_closed:
		return false   # a lobby holds no series yet: leaving it forfeits nothing
	if is_host:
		return series != null and series.stage != Series.STAGE_OVER
	if is_spectator:
		return false   # a spectator leaves freely: nothing is forfeited
	return not local_seat.last_view.is_empty() and local_seat.last_view.get("stage", "") != "over" and not host_gone


# ---------------------------------------------------------------- hosting

## Sets up the host's series from `cfg`. With `hold` (and not resuming a save) the session opens as a
## lobby: a placeholder series (never saved nor reported) carries the seat names and token until
## start_lobby_series builds the real one.
func _start_series(cfg: Dictionary, hold: bool = false) -> void:
	# Owner Q1 (6 Dec 2026): lobbies are always friends-only; an old "public_lobby" choice is dropped.
	cfg.erase("public_lobby")
	_cfg = cfg
	is_host = true
	local_seat.seat = HOST_SEAT
	if hold and not cfg.has("resume"):
		in_lobby = true
		guest_ready = false
		_build_series([cfg.get("host_name", "Host"), WAITING_NAME])
		return
	if cfg.has("resume"):
		# Resuming a saved series: only the saved opponent may take seat 1 (seat_matches).
		series = cfg["resume"]
		series.cfg.erase("public_lobby")   # saved before Q1
		client_steam_id = series.seat_ids[CLIENT_SEAT]
		_resume_token = series.client_token
		series.set_seat_cosmetics(HOST_SEAT, Customisation.local_cosmetics())   # #33: the host's choice of today
		opponent_ever_joined = false
		if hold:
			# #53 (owner, 10 Dec 2026 (b)): the saved series' lobby. Its settings are the save's and cannot change;
			# only the saved opponent can take seat 1 (anyone else watches); Resume series carries the series on.
			in_lobby = true
			resume_lobby = true
			guest_ready = false
			_cfg["best_of"] = int(series.cfg.get("best_of", 3))
			_cfg["deck_mode"] = series.seat_deck_mode(HOST_SEAT)
			guest_deck_mode = series.seat_deck_mode(CLIENT_SEAT)
			return
	else:
		_build_series([cfg.get("host_name", "Host"), WAITING_NAME])
	_attach_series()


## A new series from the session's settings, with `names` in the seats, both players' tables and card backs and the guest's
## seat binding. `more`: settings on top.
func _build_series(names: Array, more: Dictionary = {}) -> void:
	var c := _cfg.duplicate(true)
	c["names"] = names
	c["cosmetics"] = [Customisation.local_cosmetics(), guest_cosmetics.duplicate()]
	c.merge(more, true)
	series = Series.new()
	series.setup(c)
	_bind_guest()


func _bind_guest() -> void:
	series.client_token = client_token
	series.seat_ids[CLIENT_SEAT] = client_steam_id


## The guest and every spectator get the whole log with their next view.
func _restart_logs() -> void:
	_guest_log.restart()
	spectators.restart_logs()


## The mode a series is played and recorded in: the transport its opponent is connected over.
func _series_mode() -> String:
	return "steam" if _kind_of(remote_peer) == SteamTransport.KIND else "lan"


## Saves the series at its checkpoints and reports it (telemetry, statistics).
func _attach_series() -> void:
	series.checkpoint.connect(func(): SeriesStore.save(series))
	Telemetry.attach_series(series, String(series.cfg.get("mode", "lan")), "host")
	StatsObserver.attach(series, String(series.cfg.get("mode", "lan")))


# ---------------------------------------------------------------- lobby (owner, 6 Dec 2026)

## Host in the lobby: takes Best of and the host's own deck mode from `cfg` (the menu's options). Friends see
## them at once (presence, Steam lobby data, the guest's lobby view). A real change of Best of un-readies the
## guest, so they confirm it; the host's deck mode is the host's own (owner, 10 Dec 2026) and keeps them ready.
func set_lobby_config(cfg: Dictionary) -> void:
	if not (is_host and in_lobby) or resume_lobby:
		return   # #53: a saved series keeps its settings
	var changed := false
	var unready := false
	for k in ["best_of", "deck_mode"]:
		if cfg.has(k) and str(cfg[k]) != str(_cfg.get(k, "")):
			if k == "deck_mode" and not (String(cfg[k]) in Series.DECK_MODES):
				continue
			_cfg[k] = cfg[k]
			changed = true
			unready = unready or k == "best_of"
	if not changed:
		return
	if unready:
		guest_ready = false
	_publish_lobby_data()
	_broadcast()


## The lobby's per-seat deck modes: [the host's, the guest's]; "" for a player who has not chosen yet (#18).
func lobby_deck_modes() -> Array:
	return [host_deck_mode(), guest_deck_mode]


## Host: the host's own deck mode in the lobby ("" until chosen: the menu opens the lobby with nothing preselected).
func host_deck_mode() -> String:
	var m := String(_cfg.get("deck_mode", ""))
	return m if m in Series.DECK_MODES else ""


## Guest in the lobby: picks this player's own deck mode (`mode` in Series.DECK_MODES) and tells the host (now if
## connected, else once the host's lobby view arrives).
func set_lobby_deck_mode(mode: String) -> void:
	if is_host or not (mode in Series.DECK_MODES):
		return
	my_lobby_deck_mode = mode
	_send_lobby_deck_mode()


## Guest: sends my_lobby_deck_mode to the host when the host's lobby view shows another one for this seat.
func _send_lobby_deck_mode() -> void:
	if is_host or is_spectator or lobby_closed or not in_lobby or my_lobby_deck_mode == "":
		return
	if not _on_line():
		return
	var lob: Dictionary = local_seat.last_view.get("lobby", {})
	if bool(lob.get("resume", false)):
		return   # #53: a saved series' decks are the save's
	var dm: Array = lob.get("deck_modes", [])
	if dm.size() == 2 and str(dm[CLIENT_SEAT]) == my_lobby_deck_mode:
		return
	_c2s_lobby_deck.rpc_id(1, my_lobby_deck_mode)


@rpc("any_peer", "call_remote", "reliable")
func _c2s_lobby_deck(mode: Variant) -> void:
	if not (is_host and in_lobby) or resume_lobby:
		return   # #53: a saved series keeps each player's deck mode
	if api.get_remote_sender_id() != remote_peer or remote_peer == 0:
		return   # only the seated guest picks the guest seat's deck mode
	if not (mode is String) or not (String(mode) in Series.DECK_MODES):
		return   # never trust the client's types
	if String(mode) == guest_deck_mode:
		return
	guest_deck_mode = String(mode)
	_broadcast()


## Guest in the lobby: Ready up (`on`) or take it back. The host's next lobby view confirms it.
func set_lobby_ready(on: bool) -> void:
	if is_host or not in_lobby or is_spectator or lobby_closed:
		return
	if not _on_line():
		return
	_c2s_lobby_ready.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _c2s_lobby_ready(on: Variant) -> void:
	if not (is_host and in_lobby):
		return
	if api.get_remote_sender_id() != remote_peer or remote_peer == 0:
		return   # only the seated guest readies; spectators and strangers are ignored
	var want: bool = on if on is bool else false   # never trust the client's types
	if want and guest_deck_mode == "" and not resume_lobby:
		return   # owner, 10 Dec 2026, batch b (#18): a guest readies only once they have chosen a deck or draft
	if want == guest_ready:
		return
	guest_ready = want
	_status("Your guest is %s." % ("ready" if want else "not ready"))
	_broadcast()


## Host: true when the lobby may start (a guest has joined and is ready, and both players have chosen their deck or
## draft: owner, 10 Dec 2026, batch b, #18).
func lobby_can_start() -> bool:
	return is_host and in_lobby and remote_peer != 0 and guest_ready and lobby_decks_chosen()


## Host: both players have chosen their deck or draft (#18); a saved series' lobby (#53) has its decks already.
func lobby_decks_chosen() -> bool:
	return resume_lobby or (host_deck_mode() != "" and guest_deck_mode != "")


## Host: starts the held series with the lobby's settings of this moment and the joined guest in seat
## 1, and sends both players its first view (the deck choice / draft). Returns "" or why not.
func start_lobby_series() -> String:
	if not (is_host and in_lobby):
		return "There is no lobby to start."
	if remote_peer == 0:
		return "No one has joined yet."
	if not guest_ready:
		return "Your guest is not ready."
	if host_deck_mode() == "" and not resume_lobby:
		return "Choose your deck first."
	if guest_deck_mode == "" and not resume_lobby:
		return "Your guest has not chosen a deck yet."
	if resume_lobby:
		return _resume_lobby_series()
	var names := [String(series.names[HOST_SEAT]), String(series.names[CLIENT_SEAT])]
	_build_series(names, {"mode": _series_mode(), "deck_modes": lobby_deck_modes()})
	return _leave_lobby("Series started.")


## Host: the lobby's series begins or carries on, for everyone.
func _leave_lobby(text: String) -> String:
	in_lobby = false
	resume_lobby = false
	guest_ready = false
	_attach_series()
	_restart_logs()
	_status(text)
	_broadcast()
	lobby_changed.emit()
	return ""


## Host (owner, 14 Dec 2026, #18: the series result's Try again "puts you back into the lobby"): the finished series goes
## back to a lobby on the same connection and Steam lobby, with the same settings (Best of, each player's deck mode).
## The opponent, when still connected, keeps their seat (not ready: they ready up again from their own lobby screen;
## until they press Try again their result stays, GameScreen ignores lobby views over a finished series); when they
## left, the seat is open to anyone, as in a new lobby. Spectators stay and watch the lobby. False when there is no
## finished series to reopen (a guest, a live series, already a lobby).
func reopen_lobby() -> bool:
	if not is_host or in_lobby or not series_over():
		return false
	var names: Array = series.names.duplicate()
	var guest_in := remote_peer != 0
	_cfg.erase("resume")   # a resumed series' lobby is a new one now
	in_lobby = true
	resume_lobby = false
	guest_ready = false
	paused = false
	if _claim_tick != null:
		_claim_tick.stop()
	if not guest_in:
		_forget_guest()
	_build_series([names[HOST_SEAT], names[CLIENT_SEAT] if guest_in else WAITING_NAME])
	_status("")
	_publish_lobby_data()
	_broadcast()
	lobby_changed.emit()
	return true


## Guest (#18): Try again was pressed on the series result: this session waits for the host's lobby (`awaiting_lobby`).
## False when there is nothing to wait for (the host left, a spectator, the host's own session, a live series).
func await_lobby() -> bool:
	if is_host or is_spectator or host_gone or lobby_closed or not series_over():
		return false
	awaiting_lobby = true
	return true


## Host (#53): carries the saved series of a resume lobby on with its saved opponent, from where it was saved: both
## players get its view (the next game's deck choice, the rewards...) and it is saved at its checkpoints again.
func _resume_lobby_series() -> String:
	_bind_guest()
	series.cfg["mode"] = _series_mode()
	return _leave_lobby("Series resumed.")


## What a lobby screen shows, for this session's player.
func lobby_state() -> LobbyState:
	return _host_lobby() if is_host else _guest_lobby()


func _host_lobby() -> LobbyState:
	var st := LobbyState.new()
	st.role = "host"
	st.in_lobby = in_lobby
	st.best_of = int(_cfg.get("best_of", 3))
	st.deck_mode = host_deck_mode()
	st.deck_modes = lobby_deck_modes()
	st.guest_joined = remote_peer != 0
	st.guest_ready = guest_ready and st.guest_joined
	st.can_start = lobby_can_start()
	st.connected = true
	st.lobby_id = lobby_id
	st.host_avatar = SteamBridge.avatar_of(SteamBridge.my_id())
	st.guest_avatar = SteamBridge.avatar_of(client_steam_id)
	st.host_icon = PlayerProfile.icon_id()
	st.steam = transport == SteamTransport.KIND
	st.lan = lan_session != ""
	st.resume = resume_lobby
	st.scores = [0, 0]
	if series != null:
		st.host_name = SteamBridge.display_name(String(series.names[HOST_SEAT]))
		if resume_lobby:
			st.scores = series.scores.duplicate()
	if st.guest_joined:
		st.guest_icon = guest_icon
		if series != null:
			st.guest_name = SteamBridge.display_name(String(series.names[CLIENT_SEAT]))
	return st


func _guest_lobby() -> LobbyState:
	var v := local_seat.last_view
	var lob: Dictionary = v.get("lobby", {}) if String(v.get("stage", "")) == LOBBY_STAGE else {}
	var ids: Array = lob.get("ids", [0, 0])
	var host_id := int(ids[HOST_SEAT]) if ids.size() > HOST_SEAT else 0
	if host_id == 0:
		host_id = steam.host_id
	var st := LobbyState.new()
	st.role = "guest"
	st.in_lobby = in_lobby
	st.closed = lobby_closed
	st.spectator = is_spectator
	st.lobby_id = lobby_id
	st.host_avatar = SteamBridge.avatar_of(host_id)
	st.guest_avatar = SteamBridge.avatar_of(SteamBridge.my_id()) if not is_spectator else null
	st.host_icon = lobby_icon(lob, HOST_SEAT)
	st.guest_icon = lobby_icon(lob, CLIENT_SEAT) if is_spectator else PlayerProfile.icon_id()
	st.scores = [0, 0]
	if lob.is_empty():
		st.host_name = SteamBridge.name_of(host_id) if host_id != 0 and SteamBridge.available() else ""
		return st
	var names: Array = v.get("names", ["", ""])
	st.connected = true
	st.best_of = int(v.get("best_of", 3))
	st.deck_mode = String(v.get("deck_mode", ""))
	st.deck_modes = (lob.get("deck_modes", []) as Array).duplicate()
	st.host_name = SteamBridge.display_name(String(names[HOST_SEAT]))
	st.guest_name = SteamBridge.display_name(String(names[CLIENT_SEAT]))
	st.guest_joined = bool(lob.get("guest", false))
	st.guest_ready = bool(lob.get("ready", false))
	st.resume = bool(lob.get("resume", false))
	st.scores = (v.get("scores", [0, 0]) as Array).duplicate()
	return st


## Seat `seat`'s player icon in lobby view part `lob` ("icons": [host, guest]), cleaned (CloudProfile.clean_icon); "".
static func lobby_icon(lob: Dictionary, seat: int) -> String:
	var icons: Variant = lob.get("icons", [])
	if not (icons is Array) or (icons as Array).size() != 2:
		return ""
	return CloudProfile.clean_icon((icons as Array)[seat])


## The lobby view sent to seat `seat` (or a spectator) while the host holds the series: the settings,
## the seat names, the guest's ready state and, `with_ids` (a Steam recipient only), the seats' Steam ids for their
## avatars. No series content.
func lobby_view(seat: int, with_ids: bool = false) -> Dictionary:
	return {"you": seat, "stage": LOBBY_STAGE, "best_of": int(_cfg.get("best_of", 3)),
		"deck_mode": host_deck_mode(), "names": series.names.duplicate(),
		"scores": series.scores.duplicate() if resume_lobby else [0, 0], "game_no": 0, "history": [],
		"deck_ready": [false, false], "series_log": [],
		"lobby": {"ready": guest_ready and remote_peer != 0, "guest": remote_peer != 0,
			"ids": [SteamBridge.my_id(), client_steam_id if remote_peer != 0 else 0] if with_ids else [0, 0], "deck_modes": lobby_deck_modes(),
			"icons": [PlayerProfile.icon_id(), guest_icon if remote_peer != 0 else ""],
			"resume": resume_lobby}}


## Host: the settings friends' games read from the Steam lobby.
func _publish_lobby_data() -> void:
	steam.set_data({"host_name": PlayerProfile.display_name(), LOBBY_BEST_OF_KEY: str(int(_cfg.get("best_of", 3))),
		LOBBY_DECKS_KEY: host_deck_mode()})


# ---------------------------------------------------------------- hosting (transports)

## Hosts over Steam (`over_steam`: a friends-only lobby; needs SteamBridge.available()) and the local network
## (`over_lan`), together or either alone. With `hold` the session opens as a lobby (see the header). A transport that
## cannot open says so in the status; the other goes on without it.
func host_game(cfg: Dictionary, hold: bool, over_steam: bool, over_lan: bool) -> void:
	transport = SteamTransport.KIND if over_steam else LanTransport.KIND
	cfg["host_name"] = PlayerProfile.display_name()
	_start_series(cfg, hold)
	_open_peer()
	if over_lan:
		_open_lan()
	if over_steam:
		_publish_lobby_data()
		_status("Creating a Steam lobby…")
		steam.open_lobby(LOBBY_MAX_MEMBERS)
	_broadcast()


## Hosts over ENet on exactly `port`, unannounced (the --host command line, tests and dev drivers). Returns "" or why
## it failed.
func host_enet(port: int, cfg: Dictionary, hold: bool = false) -> String:
	transport = LanTransport.KIND
	var peer := lan.listen(ENET_MAX_PEERS, [port])
	if peer == null:
		return "Could not host on port %d (error %d)." % [port, lan.last_error()]
	_open_peer()
	add_link(LanTransport.KIND, peer)
	_start_series(cfg, hold)
	_status("Hosting LAN game on port %d. Waiting for an opponent…" % port)
	_broadcast()
	return ""


## Host: opens (`on`) or closes the game on the local network while it runs. Closing disconnects the players and
## spectators who came that way.
func set_lan(on: bool) -> void:
	if not is_host or _closed or on == (lan_session != ""):
		return
	if on:
		_open_lan()
	else:
		_close_lan()
	_broadcast()


## Host: adds listening peer `peer` as transport `kind` to this session's connections.
func add_link(kind: String, peer: MultiplayerPeer) -> bool:
	return _peer != null and _peer.add_link(kind, peer)


func _open_peer() -> void:
	_peer = CombinedPeer.new()
	_peer.link_lost.connect(_on_link_lost)
	api.multiplayer_peer = _peer


func _open_lan() -> void:
	var peer := lan.listen(ENET_MAX_PEERS)
	if peer == null or not add_link(LanTransport.KIND, peer):
		_status("Could not open the game on the local network (error %d)." % lan.last_error(), true)
		return
	lan_session = LanBeacon.new_session()
	if _steam_failed:
		transport = LanTransport.KIND
	_announcer.start(beacon_game)
	_log("Open on the local network, port %d." % lan.port)


func _close_lan() -> void:
	_announcer.stop()
	lan_session = ""
	if _peer != null:
		_peer.remove_link(LanTransport.KIND)


func _on_link_lost(kind: String) -> void:
	_log("The %s socket closed by itself." % kind)
	if kind == LanTransport.KIND:
		_close_lan()
	_broadcast()


func _on_steam_listening(peer: MultiplayerPeer) -> void:
	if _closed or not add_link(SteamTransport.KIND, peer):
		peer.close()
		return
	_log("Hosting Steam lobby %d." % lobby_id)
	_status("Steam lobby ready.")
	_broadcast()


## Steam could not host or join. A host stays open on the local network when it is open there.
func _on_steam_failed(text: String) -> void:
	if _closed:
		return
	_status(text, true)
	if is_host:
		_steam_failed = true
		if lan_session != "":
			transport = LanTransport.KIND
		_broadcast()


## The game as the local network sees it (LanBeacon); {} while there is nothing to join. The name is the one the player
## chose in the game: a Steam name is never broadcast.
func beacon_game() -> Dictionary:
	if not is_host or _closed or series == null or lan_session == "" or series_over():
		return {}
	var waiting := in_lobby or not opponent_ever_joined
	return {"session": lan_session, "version": SteamBridge.build_version(), "port": lan.port, "name": PlayerProfile.custom_name(),
		"best_of": int(_cfg.get("best_of", 3)) if in_lobby else int(series.cfg.get("best_of", 3)),
		"game": 0 if waiting else maxi(1, series_game_number(series.game_no, series.stage)),
		"state": "hosting" if waiting else "in_series", "seat_open": remote_peer == 0,
		"full": remote_peer != 0 and spectators.size() >= MAX_SPECTATORS}


## Host: the transport client `peer` is connected over ("" for none).
func _kind_of(peer: int) -> String:
	return _peer.kind_of(peer) if _peer != null else ""


## Host: client `peer`'s Steam id as Steam verified it; 0 over any other transport.
func _steam_id_of(peer: int) -> int:
	if _kind_of(peer) != SteamTransport.KIND:
		return 0
	return steam.platform_id(_peer.link_peer(SteamTransport.KIND), _peer.link_id_of(peer))


## Opens Steam's invite dialog for this session's lobby (SteamBridge.open_invite; tests swap it out).
func invite_friend() -> void:
	if transport == SteamTransport.KIND and lobby_id != 0:
		SteamBridge.open_invite(lobby_id)


# ---------------------------------------------------------------- joining

## Joins the game at `host`:`port` on the local network. Returns "" or why it could not start connecting.
func join_enet(host: String, port: int) -> String:
	_join_over(lan)
	lan.set_host(host, port)
	return _connect_to_host()


## Joins Steam lobby `id`.
func join_steam(id: int) -> void:
	_join_over(steam)
	_log("Joining Steam lobby %d." % id)
	_status("Joining Steam lobby…")
	steam.join_lobby(id)


func _join_over(link: NetTransport) -> void:
	_link = link
	transport = link.kind()
	is_host = false
	local_seat.seat = CLIENT_SEAT
	# One identity per install, whatever the transport or host: it is how a host knows a returning player over the
	# local network, where nothing else can be verified.
	_session_key = IDENTITY
	_token = _load_or_make_token()


func _on_lobby_ready() -> void:
	if not _closed and not is_host:
		_connect_to_host()


## A fresh connection to the host over the transport joined with. Returns "" or why it could not start.
func _connect_to_host() -> String:
	if api.multiplayer_peer != null:
		api.multiplayer_peer.close()
	var peer := _link.new_client_peer()
	if peer == null:
		var text := "Could not connect to %s (error %d)." % [_link.host_label(), _link.last_error()]
		_status(text, true)
		_reconnect_timer.start()
		return text
	api.multiplayer_peer = peer
	_watchdog.start(_link.connect_seconds())
	_status("Connecting to %s…" % _link.host_label())
	return ""


## The session token (and last command sequence) survive a client restart, so a
## crashed or relaunched client can reclaim its seat.
func _load_or_make_token() -> String:
	if _token != "":
		return _token
	var cf := AtomicFile.read_config(SESSION_FILE)
	var tok: String = cf.get_value(_session_key, "token", "")
	_seq = int(cf.get_value(_session_key, "seq", 0))
	_seq_saved = _seq
	if tok == "":
		tok = Crypto.new().generate_random_bytes(16).hex_encode()
		AtomicFile.update_config(SESSION_FILE, _session_key, {"token": tok})
	return tok


## Saves the command counter: when the host has told its own (_s2c_welcome) and when the session closes. After a crash the
## file may be behind; the host's number then corrects it at the next welcome.
func _save_seq() -> void:
	if _session_key != "":
		_seq_saved = _seq
		AtomicFile.update_config(SESSION_FILE, _session_key, {"token": _token, "seq": _seq})


## True while this session's connection is up.
func _on_line() -> bool:
	return api.multiplayer_peer != null and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


# ---------------------------------------------------------------- connection events

func _on_peer_connected(id: int) -> void:
	if not is_host:
		return
	_status("A player connected; waiting for their hello.")
	if _kind_of(id) == LanTransport.KIND:
		get_tree().create_timer(HELLO_SECONDS).timeout.connect(_cut_if_silent.bind(id))


func _cut_if_silent(id: int) -> void:
	if _kind_of(id) != "" and id != remote_peer and not spectators.has(id):
		_log("A connection never said hello; cut.")
		_peer.disconnect_peer(id)


func _on_peer_disconnected(id: int) -> void:
	if is_host and spectators.has(id):
		_drop_spectator(id)
		_broadcast()
		return
	if is_host and id == remote_peer:
		remote_peer = 0
		if in_lobby:
			_free_lobby_seat()
			return
		if series_over():
			# P batch (owner, 18 Nov): after the series nothing is paused and nobody is waited for;
			# the opponent simply left.
			_status("Your opponent left.")
			_broadcast()
			return
		paused = true
		_disconnected_at = Time.get_ticks_msec()
		_claim_tick.start()
		_status("Opponent disconnected. The match is paused until they reconnect.")
		if series.game != null:
			series.game.add_log("Connection: %s disconnected; match paused." % series.names[CLIENT_SEAT])
			Telemetry.net_pause(true)
		_broadcast()


## Host in the lobby: the guest left before the start, so the seat is open to anyone again (a new
## first bind) and nothing is paused.
func _free_lobby_seat() -> void:
	if resume_lobby:
		_forget_guest(true)
		series.client_token = _resume_token
	else:
		_forget_guest()
		_bind_guest()
		series.names[CLIENT_SEAT] = WAITING_NAME
	_status("Your guest left the lobby.")
	_broadcast()


## Host: nobody is in the guest's seat any more. With `keep_saved` (a saved series' lobby) it stays the saved opponent's:
## their Steam id, token and deck.
func _forget_guest(keep_saved: bool = false) -> void:
	client_token = ""
	opponent_ever_joined = false
	guest_ready = false
	guest_cosmetics = {}
	guest_icon = ""
	if not keep_saved:
		client_steam_id = 0
		_resume_token = ""
		guest_deck_mode = ""


func _on_connected() -> void:
	_watchdog.stop()
	_reconnect_attempts = 0
	_awaiting_view = true
	_status("Connected. Identifying…")
	# The guest's chosen name, else the Steam persona, else "Guest".
	var named := PlayerProfile.custom_name() != "" or SteamBridge.available()
	var player_name: String = PlayerProfile.display_name() if named else "Guest"
	_c2s_hello.rpc_id(1, _token, player_name, _client_log_seq())
	# Owner, 10 Dec 2026 b (#33): this player's table and card back, so the host's board shows them on our half.
	var look := Customisation.local_cosmetics()
	look["icon"] = PlayerProfile.icon_id()   # the player icon for the host's lobby seat (card collection, 10 Dec 2026)
	_c2s_cosmetics.rpc_id(1, look)


func _on_connection_failed() -> void:
	_status("Connection failed. Retrying…")
	_reconnect_timer.start()


func _on_server_disconnected() -> void:
	if in_lobby:
		# The host closed the lobby (or the link dropped) before the series started: nothing to resume.
		host_gone = true
		lobby_closed = true
		in_lobby = false
		_reconnect_timer.stop()
		_watchdog.stop()
		_drop_peer()
		_status(LOBBY_CLOSED_MESSAGE)
		lobby_changed.emit()
		return
	if series_over():
		# P batch (owner, 18 Nov): the host left (or the link dropped) after the series: there is
		# nothing to reconnect to or wait for; the final result stays and the player leaves freely.
		host_gone = true
		_reconnect_timer.stop()
		_watchdog.stop()
		_drop_peer()
		_status("Your opponent left.")
		if awaiting_lobby:
			# #18: the guest waiting for the host's lobby after Try again: the host left instead, so the wait ends as a
			# closed lobby (the lobby screen goes back to the Online page with LOBBY_CLOSED_MESSAGE).
			awaiting_lobby = false
			lobby_closed = true
			_status(LOBBY_CLOSED_MESSAGE)
			lobby_changed.emit()
		return
	if host_suspended:
		# G01: the host saved and left on purpose; there is nothing to reconnect to.
		host_gone = true
		_reconnect_timer.stop()
		_watchdog.stop()
		var sv := local_seat.last_view.duplicate()
		if not sv.is_empty():
			sv["net"] = {"paused": true, "opponent_connected": false, "host_gone": true, "suspended": true, "message": HOST_SAVED_MESSAGE}
			local_seat.deliver(sv)
		_status("The host saved the series and left.")
		return
	_status("Lost connection to the host. Reconnecting…", true)
	var v := local_seat.last_view.duplicate()
	if not v.is_empty():
		v["net"] = {"paused": true, "message": "Connection to the host was lost. Reconnecting…", "opponent_connected": false}
		local_seat.deliver(v)
	_drop_peer()
	_reconnect_timer.start()


## Host: Steam says a member left the lobby: their connection is cut now and their place frees.
func _on_steam_client_left(link_id: int) -> void:
	if not is_host or _closed or _peer == null:
		return
	var id := _peer.public_id(SteamTransport.KIND, link_id)
	if id != 0:
		_log("A member left lobby %d; closing their connection (peer %d)." % [lobby_id, id])
		_peer.drop_client(id)


## A connection step for the log (lobby ids and ports only; the owner reads it after a hang).
func _log(text: String) -> void:
	print("[net %s] %s" % [Time.get_time_string_from_system(), text])


## Closes the current connection before letting go of it. Dropping a SteamMultiplayerPeer without close() can
## leave its Steam connection to the other player open, and a later join between the same two players can then
## hang on "Connecting" (owner, 9 Dec 2026: three games worked, then neither could join the other).
func _drop_peer() -> void:
	if api == null or api.multiplayer_peer == null:
		return
	var old := api.multiplayer_peer
	api.multiplayer_peer = null
	# Deferred: this often runs inside the peer's own disconnect signal.
	old.close.call_deferred()


## A connection attempt that neither succeeds nor fails is abandoned and retried.
func _on_watchdog() -> void:
	if is_host or host_gone:
		return
	var peer := api.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		_log("No connection in time (status %d); retrying." % (peer.get_connection_status() if peer != null else -1))
		if peer != null:
			peer.close()
		api.multiplayer_peer = null
		_reconnect_timer.start()


func _try_reconnect() -> void:
	if is_host or host_gone:
		return
	_reconnect_attempts += 1
	if _link == null or _link.host_gone() or _reconnect_attempts > MAX_RECONNECT_ATTEMPTS:
		host_gone = true
		var v := local_seat.last_view.duplicate()
		v["net"] = {"paused": true, "opponent_connected": false, "host_gone": true,
			"message": "This series has ended."}
		local_seat.deliver(v)
		local_seat.status_changed.emit("Lost connection to the host for good.")
		return
	_connect_to_host()


func _client_log_seq() -> int:
	return 0 if _client_log.is_empty() else _client_log[-1]["seq"]


# ---------------------------------------------------------------- RPCs

@rpc("any_peer", "call_remote", "reliable")
func _c2s_hello(token: String, player_name: String, have_log_seq: int) -> void:
	if not is_host:
		return
	var sender := api.get_remote_sender_id()
	var steam_id := _steam_id_of(sender)
	if token.length() < TOKEN_MIN or token.length() > TOKEN_MAX:
		_s2c_error.rpc_id(sender, "Invalid session token.")
		_kick_later(sender)
		return
	# The seat is bound already, reserved for a saved series' player, or open to the first who comes.
	if not seat_matches(token, steam_id, client_token if client_token != "" else _resume_token, client_steam_id):
		# A2: seat 1 belongs to (or is reserved for) another player, so this person watches.
		_add_spectator(sender, token, player_name)
		return
	var watching := spectators.peer_with(token)
	if watching != 0:
		_drop_spectator(watching)   # cannot happen for a real player; never let one token hold both
	if remote_peer != 0 and remote_peer != sender:
		# The rightful player reconnected while the host still holds their old link.
		var old := remote_peer
		remote_peer = 0
		api.multiplayer_peer.disconnect_peer(old)
	var rejoin := client_token != ""
	client_token = token
	series.client_token = token
	if steam_id != 0:
		client_steam_id = steam_id
		series.seat_ids[CLIENT_SEAT] = steam_id
	remote_peer = sender
	paused = false
	opponent_ever_joined = true
	opponent_suspended = false
	if not rejoin and series.game_no == 0:
		series.names[CLIENT_SEAT] = NetChat.seat_name(player_name)
		if series.game != null:
			series.game.players[CLIENT_SEAT]["name"] = series.names[CLIENT_SEAT]
	elif series.game != null:
		series.game.add_log("Connection: %s reconnected; match resumed." % series.names[CLIENT_SEAT])
		Telemetry.net_pause(false)
	if rejoin and have_log_seq != 0:
		_guest_log.seq = have_log_seq
	else:
		_guest_log.restart()
	_s2c_welcome.rpc_id(sender, last_seq[CLIENT_SEAT])
	_status("%s %s." % [series.names[CLIENT_SEAT], "reconnected" if rejoin else "joined"])
	_broadcast()


## True when a player with session token `token` and verified Steam id `steam_id` (0 over the local network) may take a
## seat bound to `seat_token` and `seat_steam_id` ("" and 0: not bound, so anyone may). Over Steam the account decides
## when the seat has one; over the local network the token does, as no Steam id can be verified there.
static func seat_matches(token: String, steam_id: int, seat_token: String, seat_steam_id: int) -> bool:
	if seat_steam_id != 0 and steam_id != 0:
		return steam_id == seat_steam_id
	if seat_token != "":
		return token == seat_token
	return seat_steam_id == 0


## Host: the seated guest's table and card back (#33; sent right after their hello). Only ids this version knows
## are kept (never trusts the client's types); a spectator's or stranger's is ignored.
@rpc("any_peer", "call_remote", "reliable")
func _c2s_cosmetics(c: Variant) -> void:
	guest_cosmetics_from(api.get_remote_sender_id(), c)


## Host: takes `c` as the guest's table and card back when `sender` is the seated guest's peer (#33; see
## _c2s_cosmetics), into the lobby and the series, and tells everyone. Returns true when it was taken.
func guest_cosmetics_from(sender: int, c: Variant) -> bool:
	if not is_host or series == null:
		return false
	if sender != remote_peer or remote_peer == 0:
		return false
	var valid := Customisation.valid_cosmetics(c)
	var icon := CloudProfile.clean_icon((c as Dictionary).get("icon", "")) if c is Dictionary else ""
	if valid == guest_cosmetics and icon == guest_icon:
		return false
	guest_icon = icon
	if valid != guest_cosmetics:
		guest_cosmetics = valid
		series.set_seat_cosmetics(CLIENT_SEAT, valid)
	_broadcast()
	return true


@rpc("any_peer", "call_remote", "reliable")
func _c2s_command(seq: int, cmd: Dictionary) -> void:
	if not is_host:
		return
	var sender := api.get_remote_sender_id()
	if spectators.has(sender):
		_spectator_command(sender, cmd)
		return
	if sender != remote_peer:
		return
	if cmd.has("values"):
		# Remote clients answer choices by option index only; raw uids could be probed.
		_s2c_error.rpc_id(remote_peer, "Invalid choice format.")
		return
	var bad := sanitize_command(cmd)
	if bad != "":
		_s2c_error.rpc_id(remote_peer, bad)
		return
	_apply(CLIENT_SEAT, seq, cmd)


## Rewards v2 (design/quick-specs/rewards-v2-upgrades.md): `deck_index` names a deck copy (reward_duplicate,
## reward_upgrade, reward_remove); `card_id` also carries reward_choose and draft_bonus (-1 allowed).
const _INT_FIELDS := ["uid", "idx", "id", "index", "who", "card_id", "from_id", "target", "deck_index"]
const _STR_FIELDS := ["t", "to_type", "to_race", "category", "name", "stance", "basic_type", "basic_race", "mode"]
## Longest list of names a command may carry (a draft setup's category order, F06-05).
const _MAX_NAME_LIST := 16


## Rejects remote commands whose fields have the wrong types (never trust a client).
## Numbers are normalised to int in place. Returns "" when the command is well formed.
static func sanitize_command(cmd: Dictionary) -> String:
	if not (cmd.get("t") is String):
		return "Malformed command."
	for k in cmd.keys():
		var v = cmd[k]
		if k in _STR_FIELDS:
			if not (v is String) or (v as String).length() > 64:
				return "Malformed command."
		elif k in _INT_FIELDS:
			if not (v is int or v is float):
				return "Malformed command."
			cmd[k] = int(v)
		elif k == "indices":
			if not (v is Array) or v.size() > 64:
				return "Malformed command."
			for x in v:
				if not (x is int or x is float):
					return "Malformed command."
			cmd[k] = v.map(func(x): return int(x))
		elif k == "order":
			# F06-05 draft setup: a short list of category names (the authority checks the set).
			if not (v is Array) or v.size() > _MAX_NAME_LIST:
				return "Malformed command."
			for x in v:
				if not (x is String) or (x as String).length() > 32:
					return "Malformed command."
		elif k == "cards":
			if not (v is Array):
				return "Malformed command."
		elif k == "looks":
			# Card collection (10 Dec 2026): a custom deck's copy cosmetics; replaced by its validated copy
			# (CardCollection.clean_looks: unknown values fall back to default, sizes bounded).
			if not (v is Dictionary) or (v as Dictionary).size() > CardCollection.MAX_LOOK_IDS:
				return "Malformed command."
			cmd[k] = CardCollection.clean_looks(v)
		else:
			return "Unknown command field."
	return ""


@rpc("authority", "call_remote", "reliable")
func _s2c_view(data: PackedByteArray, raw_size: int) -> void:
	if raw_size < 8 or raw_size > MAX_VIEW_BYTES:
		return   # never unpack more than a view can be, whatever the host claims
	var raw := data.decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	var decoded: Variant = bytes_to_var(raw) if raw.size() == raw_size else null
	if not (decoded is Dictionary):
		return
	var v: Dictionary = decoded
	_merge_client_log(v)
	_awaiting_view = false
	if v.get("net", {}).get("suspended", false):
		host_suspended = true
	_status("")
	var was_lobby := in_lobby
	in_lobby = String(v.get("stage", "")) == LOBBY_STAGE
	if in_lobby:
		awaiting_lobby = false   # #18: the host's lobby is here
	local_seat.deliver(v)
	_update_presence()
	if in_lobby or was_lobby:
		lobby_changed.emit()
	if in_lobby:
		_send_lobby_deck_mode()   # the host learns (or re-learns) this guest's own deck mode
		return   # a lobby is no played game (telemetry, statistics)
	if is_spectator or v.get("spectator", false):
		return   # a spectator's watching is never reported as a played game (telemetry, statistics)
	# After delivery, so the statistics observer can never delay or break the player's view.
	Telemetry.client_view(v, transport)
	StatsObserver.client_view(v, transport)


## A2: the host seated this connection as a spectator with id `id`.
@rpc("authority", "call_remote", "reliable")
func _s2c_spectator(id: int) -> void:
	is_spectator = true
	spectator_id = id
	_status("Spectating.")


## Disconnects a refused peer after its error message has been sent.
func _kick_later(peer_id: int) -> void:
	get_tree().create_timer(0.5).timeout.connect(func():
		if api.multiplayer_peer != null and peer_id != remote_peer:
			api.multiplayer_peer.disconnect_peer(peer_id))


## Tells a (re)connecting client the last command sequence the host applied, so a
## restarted client never reuses a sequence number and resent commands stay idempotent.
@rpc("authority", "call_remote", "reliable")
func _s2c_welcome(host_last_seq: int) -> void:
	_seq = maxi(_seq, host_last_seq)
	_save_seq()


@rpc("authority", "call_remote", "reliable")
func _s2c_error(text: String) -> void:
	local_seat.status_changed.emit(text)


## Reassembles the full log from incremental deltas.
func _merge_client_log(v: Dictionary) -> void:
	if not v.has("match"):
		return
	var g: int = v["game_no"]
	if g != _client_log_game or v.get("log_reset", false):
		_client_log = []
		_client_log_game = g
	var last := _client_log_seq()
	for e in v["match"]["log"]:
		if e["seq"] > last:
			_client_log.append(e)
	v["match"]["log"] = _client_log.duplicate()


# ---------------------------------------------------------------- host command handling

func _apply(seat: int, seq: int, cmd: Dictionary) -> void:
	if in_lobby:
		_error(seat, LOBBY_NOT_STARTED)
		return
	if seat == HOST_SEAT and cmd.get("t", "") == "claim_game":
		# P-02/P-06 (user): after the wait the host may claim the current game only.
		if not paused:
			_error(seat, "Your opponent is connected.")
			return
		if claim_seconds_left() > 0:
			_error(seat, "You can claim the game in %d s." % claim_seconds_left())
			return
		last_seq[seat] = seq
		var e := series.award_game(HOST_SEAT, "%s did not reconnect" % series.names[CLIENT_SEAT])
		if e != "":
			_error(seat, e)
		_broadcast()
		return
	if seq <= last_seq[seat]:
		# Duplicate or replayed command (e.g. resent after reconnect): never re-apply.
		_send_view(seat)
		return
	if String(cmd.get("t", "")) in SPECTATOR_COMMANDS:
		last_seq[seat] = seq
		var e := set_spectator_permission(seat, int(cmd.get("id", -1)), String(cmd["t"]) == "spectator_allow")
		if e != "":
			_error(seat, e)
		_broadcast()
		return
	if String(cmd.get("t", "")) == "suspend":
		_suspend(seat, seq)
		return
	if DevCommands.is_dev(cmd):
		last_seq[seat] = seq
		_error(seat, DevCommands.OFF)   # owner, 10 Dec 2026 (b #5): no dev commands in network play, from any seat
		return
	# Forfeiting is always possible (the in-game menu's Return to menu / Quit while the opponent
	# is disconnected); everything else waits for the reconnection.
	# J6: a seat's own Trap prompts setting is applied even then (it never waits on the other seat).
	var forfeit: bool = String(cmd.get("t", "")) in ["forfeit_series", "trap_prompts"]
	if not forfeit and (paused or (remote_peer == 0 and series.stage == Series.STAGE_GAME)):
		_error(seat, "The match is paused until your opponent reconnects.")
		return
	last_seq[seat] = seq
	var err := series.submit(seat, cmd)
	if err != "":
		_error(seat, err)
	_broadcast()


## G01 Save and quit from `seat`: allowed between duels only (the series is saved there). The
## save is written again now, nothing is forfeited, and the other seat is told why its opponent
## is leaving. Like forfeiting, it works while the opponent is away.
func _suspend(seat: int, seq: int) -> void:
	last_seq[seat] = seq
	if not series.at_checkpoint() or series.stage == Series.STAGE_OVER:
		_error(seat, "A series can only be saved between duels.")
		return
	SeriesStore.save(series)
	if seat == HOST_SEAT:
		host_suspended = true
	else:
		opponent_suspended = true
	_broadcast()


func _error(seat: int, text: String) -> void:
	if seat == HOST_SEAT:
		local_seat.status_changed.emit(text)
	elif remote_peer != 0:
		_s2c_error.rpc_id(remote_peer, text)


func _broadcast() -> void:
	if not is_host:
		return
	_update_presence()
	_send_view(HOST_SEAT)
	_send_view(CLIENT_SEAT)
	for pid in spectators.peers():
		_send_spectator_view(pid)
	if in_lobby:
		lobby_changed.emit()


## Q2: the rich presence this session stands for, [state, data] (SteamBridge.set_presence): a host
## waiting for its opponent is "hosting" (best_of, lobby_id; the lobby is 0 on LAN), a player of a live
## series "in_series" (game: the game being played or next, best_of), anyone else "online" (a series
## that is over, a spectator, a client before the host's first view or after the host left).
func presence_now() -> Array:
	if is_host:
		if in_lobby:
			return ["hosting", _with_lan({"best_of": int(_cfg.get("best_of", 1)), "lobby_id": lobby_id})]
		if series == null or series.stage == Series.STAGE_OVER:
			return ["online", {}]
		var best := int(series.cfg.get("best_of", 1))
		if not opponent_ever_joined:
			return ["hosting", _with_lan({"best_of": best, "lobby_id": lobby_id})]
		return ["in_series", _with_lan({"game": maxi(1, series_game_number(series.game_no, series.stage)), "best_of": best})]
	var v := local_seat.last_view
	if is_spectator or v.is_empty() or host_gone or String(v.get("stage", "")) in [Series.STAGE_OVER, LOBBY_STAGE]:
		return ["online", {}]
	return ["in_series", {"game": maxi(1, series_game_number(int(v.get("game_no", 0)), String(v.get("stage", "")))),
		"best_of": int(v.get("best_of", 1))}]


## Presence data `d` with the game's local network id while it is open there ("lan").
func _with_lan(d: Dictionary) -> Dictionary:
	if lan_session != "":
		d["lan"] = lan_session
	return d


## The game a series is on for presence: during a game its number; between games (deck choice,
## rewards, choosing who goes first) the next one.
static func series_game_number(game_no: int, stage: String) -> int:
	return game_no if stage == Series.STAGE_GAME else game_no + 1


## Publishes presence_now() to Steam friends when it changed (or when another session published since:
## this session takes the presence back). A closed session publishes nothing.
func _update_presence() -> void:
	if _closed:
		return
	var p := presence_now()
	if p == _presence_set and SteamBridge.owns_presence(self):
		return
	_presence_set = p
	SteamBridge.session_presence(self, String(p[0]), p[1])


func _net_info(seat: int) -> Dictionary:
	var connected := remote_peer != 0
	var msg := ""
	var via := transport if seat == HOST_SEAT else _kind_of(remote_peer)
	var lobby := lobby_id if via == SteamTransport.KIND else 0
	if series_over():
		# P batch: after the series an absent opponent pauses nothing and needs no message.
		return {"paused": false, "opponent_connected": connected, "message": "",
			"transport": via, "is_host": seat == HOST_SEAT, "lobby": lobby, "claim_in": -1,
			"suspended": host_suspended and seat == CLIENT_SEAT, "spectators": spectators.list(seat)}
	if not connected:
		msg = "Opponent disconnected — match paused, waiting for them to reconnect." if opponent_ever_joined else "Waiting for an opponent to join…"
		if opponent_suspended:
			msg = OPPONENT_SAVED_MESSAGE
	# #7 (owner, 18 Dec 2026): a player who saved and left is gone from the moment the other side hears of it, not only
	# once their connection times out (on Steam that can take a while).
	var host_left := host_suspended and seat == CLIENT_SEAT
	var guest_left := opponent_suspended and seat == HOST_SEAT
	if host_left:
		return {"paused": true, "opponent_connected": false, "message": HOST_SAVED_MESSAGE, "transport": via, "is_host": false,
			"lobby": lobby, "claim_in": -1, "suspended": true, "spectators": spectators.list(seat)}
	if guest_left:
		msg = OPPONENT_SAVED_MESSAGE
	return {"paused": (not connected and opponent_ever_joined) or guest_left, "opponent_saved": guest_left, "opponent_connected": connected, "message": msg if seat == HOST_SEAT else "",
		"transport": via, "is_host": seat == HOST_SEAT, "lobby": lobby,
		"claim_in": claim_seconds_left() if seat == HOST_SEAT and paused else -1,
		"suspended": host_suspended and seat == CLIENT_SEAT,
		"spectators": spectators.list(seat)}


func _send_view(seat: int) -> void:
	var via := transport if seat == HOST_SEAT else _kind_of(remote_peer)
	var v := lobby_view(seat, via == SteamTransport.KIND) if in_lobby else series.view_for(seat)
	v["net"] = _net_info(seat)
	if seat == HOST_SEAT:
		local_seat.deliver(v)
		return
	if remote_peer == 0:
		return
	_trim_log(v, _guest_log)
	_ship_view(remote_peer, v, "seat %d" % seat)


## Leaves in `v` only the log entries after those `sent` counts (all of them, with "log_reset", when that was another
## game), and moves `sent` on.
func _trim_log(v: Dictionary, sent: NetSpectators.LogSent) -> void:
	if not v.has("match"):
		return
	var full: Array = v["match"]["log"]
	if sent.game != series.game_no:
		sent.seq = 0
		sent.game = series.game_no
		v["log_reset"] = true
	var delta: Array = full.filter(func(e): return e["seq"] > sent.seq)
	if delta.size() > MAX_LOG_RESEND:
		delta = delta.slice(delta.size() - MAX_LOG_RESEND)
	v["match"]["log"] = delta
	if not full.is_empty():
		sent.seq = full[-1]["seq"]


func _ship_view(peer: int, v: Dictionary, who: String) -> void:
	var raw := var_to_bytes(v)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.size() > VIEW_SIZE_WARNING:
		push_warning("NetSession: view for %s is %d bytes compressed (Steam limit 512 KB)." % [who, packed.size()])
	_s2c_view.rpc_id(peer, packed, raw.size())


# ---------------------------------------------------------------- spectators (A2, host)

## Seats `peer` as a spectator (or refuses: too many spectators).
func _add_spectator(peer: int, token: String, player_name: String) -> void:
	var old := spectators.peer_with(token, peer)
	if old != 0:
		# The same person reconnected before the old link timed out.
		_drop_spectator(old, false)
		api.multiplayer_peer.disconnect_peer(old)
	if spectators.size() >= MAX_SPECTATORS:
		_s2c_error.rpc_id(peer, SPECTATORS_FULL)
		_kick_later(peer)
		return
	var nm := NetChat.clean_name(player_name)
	_s2c_spectator.rpc_id(peer, spectators.add(peer, nm, token).id)
	_status("%s is spectating." % nm)
	system_chat("%s is now spectating." % nm)
	_broadcast()


## Forgets spectator `peer` and every permission given to them (a spectator who comes back starts
## from the default view again).
func _drop_spectator(peer: int, announce: bool = true) -> void:
	var sp := spectators.drop(peer)
	if sp == null:
		return
	_chat_guard.forget(peer)
	if announce:
		system_chat("%s stopped spectating." % sp.name)


## Player `seat` allows (`on`) or stops spectator `id` seeing their cards. Allowing also turns the
## spectator to that player's side, so they see what they were let in to see; stopping reverts them
## to the default (redacted) view at once. Returns "" or a player-facing error.
func set_spectator_permission(seat: int, id: int, on: bool) -> String:
	var sp := spectators.of(spectators.peer_of(id))
	if sp == null:
		return "That spectator has left."
	if on == spectators.may_see(seat, id):
		return ""
	spectators.allow(seat, sp, on)
	system_chat(("%s lets %s see their cards." if on else "%s no longer lets %s see their cards.") % [series.names[seat], sp.name])
	return ""


## A spectator's command: only choosing whose side to watch; everything else is refused.
func _spectator_command(peer: int, cmd: Dictionary) -> void:
	var bad := sanitize_command(cmd)
	if bad == "" and String(cmd["t"]) == "spectate_follow" and int(cmd.get("who", -1)) in [0, 1]:
		var sp := spectators.of(peer)
		if sp.follow != int(cmd["who"]):
			sp.follow = int(cmd["who"])
			sp.sent_log.restart()
		_send_spectator_view(peer)
		return
	_s2c_error.rpc_id(peer, SPECTATOR_REFUSED)


func _send_spectator_view(peer: int) -> void:
	if not spectators.has(peer) or series == null:
		return
	var sp := spectators.of(peer)
	var seat := sp.follow
	var allowed := spectators.may_see(seat, sp.id)
	var v := series.spectator_view(seat, seat if allowed else -1)
	if in_lobby:
		v = lobby_view(seat, _kind_of(peer) == SteamTransport.KIND)
		v["spectator"] = true
	var away := remote_peer == 0 and opponent_ever_joined and not series_over()
	v["net"] = {"spectator": true, "spec_id": sp.id, "follow": seat, "allowed": allowed,
		"allowed_by": [spectators.may_see(0, sp.id), spectators.may_see(1, sp.id)],
		"paused": away, "opponent_connected": remote_peer != 0, "transport": _kind_of(peer), "is_host": false,
		"lobby": lobby_id if _kind_of(peer) == SteamTransport.KIND else 0, "claim_in": -1, "suspended": host_suspended, "spectator_count": spectators.size(),
		"people": spectators.people(),
		"message": ("%s disconnected. The match is paused until they reconnect." % series.names[CLIENT_SEAT]) if away else ""}
	_trim_log(v, sp.sent_log)
	_ship_view(peer, v, "spectator %d" % sp.id)


# ---------------------------------------------------------------- chat (A1)

## Sends a chat message from this session's user. Returns "" or why it was not sent.
func send_chat(text: String) -> String:
	var clean := NetChat.sanitize(text)
	if clean == "":
		return "empty"
	if is_host:
		return _host_chat(0, String(series.names[HOST_SEAT]), "player", HOST_SEAT, clean)
	if not _on_line():
		return "Not connected to the host."
	if not _chat_guard.allow(0, Time.get_ticks_msec()):
		_on_chat({"from": "", "role": "notice", "seat": -1, "text": NetChat.SLOW_DOWN})
		return NetChat.SLOW_DOWN
	_c2s_chat.rpc_id(1, clean)
	return ""


## A system line for everyone (someone started or stopped watching, a permission changed).
func system_chat(text: String) -> void:
	if is_host:
		_relay_chat({"from": "", "role": "system", "seat": -1, "text": NetChat.sanitize(text)})


@rpc("any_peer", "call_remote", "reliable")
func _c2s_chat(text: String) -> void:
	if not is_host:
		return
	var sender := api.get_remote_sender_id()
	if sender == remote_peer and remote_peer != 0:
		_host_chat(sender, String(series.names[CLIENT_SEAT]), "player", CLIENT_SEAT, text)
	elif spectators.has(sender):
		_host_chat(sender, spectators.of(sender).name, "spectator", -1, text, spectators.of(sender).id)


## Host: cleans, rate-limits and relays one message from `key` (0 = the host itself, else a peer).
## `sid` is a spectator sender's spectator id (J21: viewers mute by it), -1 for a player.
func _host_chat(key: int, from: String, role: String, seat: int, text: String, sid: int = -1) -> String:
	var clean := NetChat.sanitize(String(text))
	if clean == "":
		return "empty"
	if not _chat_guard.allow(key, Time.get_ticks_msec()):
		_notice(key, NetChat.SLOW_DOWN)
		return NetChat.SLOW_DOWN
	_relay_chat({"from": NetChat.clean_name(from), "role": role, "seat": seat, "sid": sid, "text": clean})
	return ""


## A notice for one sender only (host: 0 is the host itself).
func _notice(key: int, text: String) -> void:
	var e := {"from": "", "role": "notice", "seat": -1, "text": text}
	if key == 0:
		_on_chat(e)
	else:
		_s2c_chat.rpc_id(key, e)


## Host: delivers `e` to the client player, every spectator and the host's own chat.
func _relay_chat(e: Dictionary) -> void:
	for pid in _chat_peers():
		_s2c_chat.rpc_id(pid, e)
	_on_chat(e)


func _chat_peers() -> Array:
	var out := spectators.peers()
	if remote_peer != 0:
		out.append(remote_peer)
	return out


@rpc("authority", "call_remote", "reliable")
func _s2c_chat(e: Dictionary) -> void:
	var line := NetChat.checked_line(e)
	if not line.is_empty():
		_on_chat(line)


func _on_chat(e: Dictionary) -> void:
	if String(e.get("text", "")) == "":
		return
	e["at"] = int(Time.get_unix_time_from_system())
	chat_log.append(e)
	if chat_log.size() > NetChat.HISTORY:
		chat_log.pop_front()
	chat_received.emit(e)


# ---------------------------------------------------------------- cursor (A2)

## True when this session's player has a spectator allowed to see their cards (only then is the
## cursor sent).
func cursor_wanted() -> bool:
	if is_spectator:
		return false
	if is_host:
		return spectators.anyone_may_see(HOST_SEAT)
	for sp in local_seat.last_view.get("net", {}).get("spectators", []):
		if sp.get("allowed", false):
			return true
	return false


## Sends this player's cursor (normalised board space; see CursorTrack). The caller throttles.
func send_cursor(pos: Vector2) -> void:
	if is_spectator or not CursorTrack.valid(pos):
		return
	if is_host:
		_relay_cursor(HOST_SEAT, pos)
	elif _on_line():
		_c2s_cursor.rpc_id(1, pos.x, pos.y)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c2s_cursor(x: float, y: float) -> void:
	if is_host and api.get_remote_sender_id() == remote_peer and remote_peer != 0:
		_relay_cursor(CLIENT_SEAT, Vector2(x, y))


## Host: passes seat `seat`'s cursor on to the spectators who may have it.
func _relay_cursor(seat: int, pos: Vector2) -> void:
	if not CursorTrack.valid(pos):
		return
	for pid in spectators.cursor_peers(seat, Time.get_ticks_msec()):
		_s2c_cursor.rpc_id(pid, seat, pos.x, pos.y)


@rpc("authority", "call_remote", "unreliable_ordered")
func _s2c_cursor(seat: int, x: float, y: float) -> void:
	if is_spectator and seat in [0, 1]:
		cursor_received.emit(seat, Vector2(x, y))


# ---------------------------------------------------------------- client sending

## Sends a local command: applied directly on the host, forwarded over RPC on a client.
func send_from_local(cmd: Dictionary) -> void:
	if is_host:
		_apply(HOST_SEAT, last_seq[HOST_SEAT] + 1, cmd)
		return
	if is_spectator and String(cmd.get("t", "")) != "spectate_follow":
		local_seat.status_changed.emit(SPECTATOR_REFUSED)   # the host refuses them too
		return
	if not _on_line():
		local_seat.status_changed.emit("Not connected to the host.")
		return
	if _awaiting_view:
		# Just reconnected: the screen may be stale until the host's fresh view arrives.
		local_seat.status_changed.emit("Reconnecting — please wait for the board to refresh.")
		return
	_seq += 1
	_c2s_command.rpc_id(1, _seq, cmd)


## Tells the player and the log about a connection step. `trouble`: the game screen shows it too. An empty text clears the
## line.
func _status(text: String, trouble: bool = false) -> void:
	if text != "":
		_log(text)
	session_status.emit(text)
	if trouble:
		local_seat.status_changed.emit(text)
