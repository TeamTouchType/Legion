class_name NetSession
extends Node
## Two-player network session over Godot's high-level multiplayer, independent of
## transport: ENet (LAN/dev) or SteamMultiplayerPeer (Steam lobbies/invites).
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

## THE LAN SWITCH (the one place). LAN play over ENet (Host LAN / Join LAN panels, `--host=` / `--join=`, resuming a
## saved LAN series) is switched off for players (owner, 10 Dec 2026: "lan we may put back so keep it in but
## inaccessible"). All the LAN code stays, and Steam uses the same session, so only the ways in are guarded: the
## main menu's two LAN panels (MainMenu._leaf_panel), Main's LAN starters, `_resume` and the command line, and
## SavedGames (which hides the saves of a LAN series; they stay on disk). Set to true to bring LAN back, nothing else
## needs to change. It does not gate this class or SessionLauncher, so the network-layer tests drive them directly;
## tests of the menu's LAN panels switch it on in before() and off again in after().
static var lan_enabled := false

signal lobbies_found(lobbies: Array)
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
## Steam virtual ports a lobby's connection may use (steam_port_for): never 0, the port every session used before.
const STEAM_PORT_SPAN := 30000
## Steam's lobby member changes that mean the member is gone (left, disconnected, kicked, banned).
const CHAT_MEMBER_GONE := 2 | 4 | 8 | 16
## ENet slots: the client, a reconnecting client's second link, and the spectators.
const ENET_MAX_PEERS := 2 + MAX_SPECTATORS
## Player-facing refusal of a spectator's game command.
const SPECTATOR_REFUSED := "Spectators watch the game; they cannot take actions."
const SPECTATORS_FULL := "This game already has the most spectators it allows."
## Commands a player may send about spectators (handled by the session, never by the series).
const SPECTATOR_COMMANDS := ["spectator_allow", "spectator_revoke"]
const RECONNECT_INTERVAL := 2.0
const CONNECT_WATCHDOG := 10.0
## A first Steam P2P connection may first fetch the relay network config and punch through NAT; the
## LAN watchdog's 10 s could abandon it just before it succeeds and start again, over and over.
const STEAM_CONNECT_WATCHDOG := 25.0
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
const SESSION_FILE := "user://legion_sessions.cfg"
const VIEW_SIZE_WARNING := 400000        # Steam reliable messages are limited to 512 KB
const MAX_LOG_RESEND := 400              # full log resends are capped to keep views small

var is_host := false
var series: Series
var local_seat: NetSeat
var api: SceneMultiplayer
var transport := ""             # "enet" | "steam"
var remote_peer: int = 0        # host: the bound client peer id
var client_token := ""          # host: token the client seat is bound to
var client_steam_id := 0        # host (Steam): SteamID the client seat is bound to
var paused := false
var opponent_ever_joined := false
var last_seq := [0, 0]          # host: last applied command seq per seat
var _log_sent := [0, 0]         # host: last log seq sent per seat
var _log_game_sent := [-1, -1]  # host: game number the log deltas refer to
var _client_log: Array = []     # client: accumulated log for the current game
var _client_log_game := -1
var _seq := 0                   # client: outgoing command counter
var _token := ""                # client: our session token
var _session_key := ""          # client: which host/lobby the token belongs to
var _awaiting_view := false     # client: connected but no fresh view yet (sends blocked)
var _reconnect_attempts := 0
var _requested_lobby := 0
var host_gone := false
var _enet_addr := ""
var _enet_port := 0
var _steam_host_id := 0
## The Steam virtual port of this lobby's connection (steam_port_for(lobby id); the host listens on it, guests and
## spectators connect to it).
var _steam_port := 0
var lobby_id := 0
var _reconnect_timer: Timer
var _watchdog: Timer
var _claim_tick: Timer
var _cfg: Dictionary = {}
var raw_received: Array = []    # client: decoded payloads, kept for redaction tests
var _disconnected_at := 0       # host: when the client dropped (msec)
var claim_wait_seconds := 60    # P-02: host may claim the current game after this wait
var _resume_token := ""         # host: seat-1 token from a resumed save
## G01 Save and quit: the host left with the series saved (host: about to leave; client: told so).
var host_suspended := false
## G01: the client left with Save and quit (host side; cleared when the client rejoins).
var opponent_suspended := false
## Host: peer id -> {"id", "name", "token", "follow": watched seat, "log_sent", "log_game"}.
var spectators: Dictionary = {}
## Host: per player seat, the spectator ids that player allows to see their cards.
var spectator_allow: Array = [{}, {}]
var _next_spec_id := 1
## Client: this session watches (the host said so); it never sends game commands.
var is_spectator := false
## Client: the host's id for this spectator.
var spectator_id := 0
## Chat history of this session (memory only; NetChat.HISTORY entries).
var chat_log: Array = []
var _chat_guard := NetChat.Guard.new()   # host: per sender; client: its own sends
var _cursor_last := [0, 0]               # host: last relayed cursor per seat (msec)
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
	return maxi(0, claim_wait_seconds - (Time.get_ticks_msec() - _disconnected_at) / 1000)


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
	_watchdog.wait_time = CONNECT_WATCHDOG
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


func _exit_tree() -> void:
	close()


## Ends this session now: presence back to "online", the connection closed, the Steam lobby left (the
## lobby screen's close, leaving, quitting). Safe to call more than once; freeing the node calls it too.
## G6: the presence goes back to "online" only while this session still owns it. The launcher frees a
## finished session at the end of the frame, after the next session may already have published its
## lobby ("hosting"); the old session's "online" then wiped that lobby from the friends' lists.
func close() -> void:
	if not _closed:
		_log("Closing the session (lobby %d)." % lobby_id)
	_closed = true
	if not _presence_set.is_empty():
		SteamBridge.release_session_presence(self)
		_presence_set = ["online", {}]
	if api != null and api.multiplayer_peer != null:
		api.multiplayer_peer.close()
		api.multiplayer_peer = null
	if SteamBridge.available() and SteamBridge.steam().lobby_chat_update.is_connected(_on_lobby_member_change):
		SteamBridge.steam().lobby_chat_update.disconnect(_on_lobby_member_change)
	if lobby_id != 0 and SteamBridge.available():
		SteamBridge.steam().leaveLobby(lobby_id)
	lobby_id = 0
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
		series = Series.new()
		var lc := cfg.duplicate(true)
		lc["names"] = [cfg.get("host_name", "Host"), WAITING_NAME]
		lc["cosmetics"] = [Customisation.local_cosmetics(), guest_cosmetics.duplicate()]   # #33
		series.setup(lc)
		return
	if cfg.has("resume"):
		# Resuming a saved series: the original opponent rejoins (any token on first bind;
		# on Steam the saved SteamID must match).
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
		series = Series.new()
		var c := cfg.duplicate(true)
		c["names"] = [cfg.get("host_name", "Host"), WAITING_NAME]
		c["cosmetics"] = [Customisation.local_cosmetics(), guest_cosmetics.duplicate()]   # #33
		series.setup(c)
	_attach_series()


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
	if api.multiplayer_peer == null or api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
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
	if api.multiplayer_peer == null or api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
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
	in_lobby = false
	guest_ready = false
	series = Series.new()
	var c := _cfg.duplicate(true)
	c["names"] = names
	c["deck_modes"] = lobby_deck_modes()   # each player's own deck or draft (owner, 10 Dec 2026)
	c["cosmetics"] = [Customisation.local_cosmetics(), guest_cosmetics.duplicate()]   # #33: each player's table and back
	series.setup(c)
	series.client_token = client_token
	series.seat_ids[CLIENT_SEAT] = client_steam_id
	_attach_series()
	# Everyone gets the whole log of the new series.
	_log_sent[CLIENT_SEAT] = 0
	_log_game_sent[CLIENT_SEAT] = -1
	for pid in spectators.keys():
		spectators[pid]["log_sent"] = 0
		spectators[pid]["log_game"] = -1
	_status("Series started.")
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
		client_token = ""
		client_steam_id = 0
		_resume_token = ""
		opponent_ever_joined = false
		guest_deck_mode = ""
		guest_cosmetics = {}
		guest_icon = ""
	series = Series.new()
	var lc := _cfg.duplicate(true)
	lc["names"] = [names[HOST_SEAT], names[CLIENT_SEAT] if guest_in else WAITING_NAME]
	lc["cosmetics"] = [Customisation.local_cosmetics(), guest_cosmetics.duplicate()]   # #33
	series.setup(lc)
	series.client_token = client_token
	series.seat_ids[CLIENT_SEAT] = client_steam_id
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
	in_lobby = false
	resume_lobby = false
	guest_ready = false
	series.client_token = client_token
	series.seat_ids[CLIENT_SEAT] = client_steam_id
	_attach_series()
	_log_sent[CLIENT_SEAT] = 0
	_log_game_sent[CLIENT_SEAT] = -1
	for pid in spectators.keys():
		spectators[pid]["log_sent"] = 0
		spectators[pid]["log_game"] = -1
	_status("Series resumed.")
	_broadcast()
	lobby_changed.emit()
	return ""


## What a lobby screen shows (host or guest): {"role": "host" | "guest", "in_lobby", "best_of",
## "deck_mode" (the host's), "deck_modes" ([host, guest]: each player's own), "host_name", "guest_name", "guest_joined", "guest_ready", "can_start", "connected" (a
## guest has the host's lobby view), "closed" (the host closed it), "spectator", "lobby_id",
## "host_avatar", "guest_avatar" (Steam avatars, null without Steam), "host_icon", "guest_icon" (each player's chosen
## icon id: a card icon shows instead of the Steam avatar), "resume" (#53: a saved series' lobby), "scores"
## (its score, [0, 0] otherwise)}.
func lobby_state() -> Dictionary:
	if is_host:
		var gid := client_steam_id
		return {"role": "host", "in_lobby": in_lobby, "best_of": int(_cfg.get("best_of", 3)),
			"deck_mode": host_deck_mode(), "deck_modes": lobby_deck_modes(),
			"host_name": _display(String(series.names[HOST_SEAT])) if series != null else "",
			"guest_name": _display(String(series.names[CLIENT_SEAT])) if series != null and remote_peer != 0 else "",
			"guest_joined": remote_peer != 0, "guest_ready": guest_ready and remote_peer != 0, "can_start": lobby_can_start(),
			"connected": true, "closed": false, "spectator": false, "lobby_id": lobby_id,
			"host_avatar": SteamBridge.avatar_of(SteamBridge.my_id()), "guest_avatar": SteamBridge.avatar_of(gid) if gid != 0 else null,
			"host_icon": PlayerProfile.icon_id(), "guest_icon": guest_icon if remote_peer != 0 else "",
			"resume": resume_lobby, "scores": series.scores.duplicate() if resume_lobby and series != null else [0, 0]}
	var v := local_seat.last_view
	var lob: Dictionary = v.get("lobby", {}) if String(v.get("stage", "")) == LOBBY_STAGE else {}
	var names: Array = v.get("names", ["", ""]) if not lob.is_empty() else ["", ""]
	var ids: Array = lob.get("ids", [0, 0])
	var host_id := int(ids[HOST_SEAT]) if ids.size() > HOST_SEAT else 0
	if host_id == 0:
		host_id = _steam_host_id
	return {"role": "guest", "in_lobby": in_lobby, "best_of": int(v.get("best_of", 3)) if not lob.is_empty() else 0,
		"deck_mode": String(v.get("deck_mode", "")) if not lob.is_empty() else "",
		"deck_modes": (lob.get("deck_modes", []) as Array).duplicate(),
		"host_name": _display(String(names[HOST_SEAT])) if not lob.is_empty() else (SteamBridge.name_of(host_id) if host_id != 0 and SteamBridge.available() else ""),
		"guest_name": _display(String(names[CLIENT_SEAT])), "guest_joined": bool(lob.get("guest", false)),
		"guest_ready": bool(lob.get("ready", false)), "can_start": false, "connected": not lob.is_empty(),
		"closed": lobby_closed, "spectator": is_spectator, "lobby_id": lobby_id,
		"host_avatar": SteamBridge.avatar_of(host_id) if host_id != 0 else null,
		"guest_avatar": SteamBridge.avatar_of(SteamBridge.my_id()) if not is_spectator else null,
		"host_icon": lobby_icon(lob, HOST_SEAT), "guest_icon": lobby_icon(lob, CLIENT_SEAT) if is_spectator else PlayerProfile.icon_id(),
		"resume": bool(lob.get("resume", false)), "scores": (v.get("scores", [0, 0]) as Array).duplicate() if not lob.is_empty() else [0, 0]}


## Seat `seat`'s player icon in lobby view part `lob` ("icons": [host, guest]), cleaned (CloudProfile.clean_icon); "".
static func lobby_icon(lob: Dictionary, seat: int) -> String:
	var icons: Variant = lob.get("icons", [])
	if not (icons is Array) or (icons as Array).size() != 2:
		return ""
	return CloudProfile.clean_icon((icons as Array)[seat])


## `n` as shown on a seat (Steam persona names with their first letter capitalised).
static func _display(n: String) -> String:
	return SteamBridge.display_name(n)


## The lobby view sent to seat `seat` (or a spectator) while the host holds the series: the settings,
## the seat names, the guest's ready state and the seats' Steam ids (for avatars). No series content.
func lobby_view(seat: int) -> Dictionary:
	var host_id := SteamBridge.my_id() if transport == "steam" else 0
	return {"you": seat, "stage": LOBBY_STAGE, "best_of": int(_cfg.get("best_of", 3)),
		"deck_mode": host_deck_mode(), "names": series.names.duplicate(),
		"scores": series.scores.duplicate() if resume_lobby else [0, 0], "game_no": 0, "history": [],
		"deck_ready": [false, false], "series_log": [],
		"lobby": {"ready": guest_ready and remote_peer != 0, "guest": remote_peer != 0,
			"ids": [host_id, client_steam_id if remote_peer != 0 else 0], "deck_modes": lobby_deck_modes(),
			"icons": [PlayerProfile.icon_id(), guest_icon if remote_peer != 0 else ""],
			"resume": resume_lobby}}


## Host (Steam): the lobby data friends' games read (the game tag, the host and the settings).
func _publish_lobby_data() -> void:
	if transport != "steam" or lobby_id == 0 or not SteamBridge.available():
		return
	var s := SteamBridge.steam()
	s.setLobbyData(lobby_id, SteamBridge.LOBBY_GAME_KEY, SteamBridge.LOBBY_GAME_VALUE)
	s.setLobbyData(lobby_id, "host_name", PlayerProfile.display_name())   # the chosen name (owner, 9 Dec 2026)
	s.setLobbyData(lobby_id, LOBBY_BEST_OF_KEY, str(int(_cfg.get("best_of", 3))))
	s.setLobbyData(lobby_id, LOBBY_DECKS_KEY, host_deck_mode())


# ---------------------------------------------------------------- hosting (transports)

## Hosts over ENet on `port`. With `hold` the session opens as a lobby (see the header).
func host_enet(port: int, cfg: Dictionary, hold: bool = false) -> String:
	transport = "enet"
	var peer := ENetMultiplayerPeer.new()
	# Slots for the client, its second link while reconnecting (before ENet times out the old one)
	# and the spectators (A2).
	var err := peer.create_server(port, ENET_MAX_PEERS)
	if err != OK:
		return "Could not host on port %d (error %d)." % [port, err]
	api.multiplayer_peer = peer
	_start_series(cfg, hold)
	_status("Hosting LAN game on port %d. Waiting for an opponent…" % port)
	_broadcast()
	return ""


## Hosts a friends-only Steam lobby. With `hold` the session opens as a lobby (see the header).
func host_steam(cfg: Dictionary, hold: bool = false) -> void:
	transport = "steam"
	var s := SteamBridge.steam()
	cfg["host_name"] = PlayerProfile.display_name()   # the chosen name, else the persona (owner, 9 Dec 2026)
	_start_series(cfg, hold)
	# Owner Q1 (6 Dec 2026): always friends-only. Such a lobby never appears in lobby searches; friends
	# see it through the host's rich presence (SteamBridge.friends: lobby_id) and join it from the Join
	# Game screen, Steam's "Join Game" or an invite. G6: SteamBridge routes Steam's answer here, or leaves
	# the lobby if this session is gone by then.
	SteamBridge.create_lobby(_on_lobby_created, LOBBY_MAX_MEMBERS)
	_status("Creating a Steam lobby…")
	_broadcast()


func _on_lobby_created(connect: int, id: int) -> void:
	var s := SteamBridge.steam()
	if _closed or not is_host or lobby_id != 0:
		# Not this session's lobby (a closed session, or a second create result): never keep it open.
		if connect == 1 and id != lobby_id:
			s.leaveLobby(id)
		return
	if connect != 1:
		_status("Could not create a Steam lobby (result %d)." % connect)
		return
	lobby_id = id
	_publish_lobby_data()
	s.setLobbyJoinable(id, true)
	if not s.lobby_chat_update.is_connected(_on_lobby_member_change):
		s.lobby_chat_update.connect(_on_lobby_member_change)
	var peer := SteamMultiplayerPeer.new()
	_steam_port = steam_port_for(id)
	var err := peer.create_host(_steam_port)
	_log("Hosting Steam lobby %d on virtual port %d (result %d)." % [id, _steam_port, err])
	if err != OK:
		# Friends must not be offered a lobby nobody can connect to: leave it and stop advertising it.
		s.leaveLobby(id)
		lobby_id = 0
		_status("Could not open the Steam host socket (error %d)." % err)
		_broadcast()
		return
	_drop_peer()
	api.multiplayer_peer = peer
	# Owner feedback 2026-10-18: hosting only opens the lobby; the deck choice screen's
	# "Invite a Steam friend" button opens the invite dialog.
	_status("Steam lobby ready. Invite a friend with the Invite button.")
	_broadcast()


## Opens Steam's invite dialog for this session's lobby (SteamBridge.open_invite; tests swap it out).
func invite_friend() -> void:
	if transport == "steam" and lobby_id != 0:
		SteamBridge.open_invite(lobby_id)


# ---------------------------------------------------------------- joining

func join_enet(host: String, port: int) -> String:
	transport = "enet"
	_enet_addr = host
	_enet_port = port
	is_host = false
	local_seat.seat = CLIENT_SEAT
	# One LAN identity per install: a resumed series must recognise the player even if
	# they type the host address differently (localhost vs 127.0.0.1, new port).
	_session_key = "enet"
	_token = _load_or_make_token()
	return _connect_enet()


func _connect_enet() -> String:
	if api.multiplayer_peer != null:
		api.multiplayer_peer.close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(_enet_addr, _enet_port)
	if err != OK:
		return "Could not connect to %s:%d (error %d)." % [_enet_addr, _enet_port, err]
	api.multiplayer_peer = peer
	_watchdog.start()
	_status("Connecting to %s:%d…" % [_enet_addr, _enet_port])
	return ""


func browse_steam() -> void:
	var s := SteamBridge.steam()
	if not s.lobby_match_list.is_connected(_on_lobby_list):
		s.lobby_match_list.connect(_on_lobby_list)
	s.addRequestLobbyListStringFilter(SteamBridge.LOBBY_GAME_KEY, SteamBridge.LOBBY_GAME_VALUE, 0)
	s.addRequestLobbyListDistanceFilter(3)
	s.requestLobbyList()
	_status("Searching for public Legion lobbies…")


func _on_lobby_list(lobbies: Array) -> void:
	var s := SteamBridge.steam()
	var out := []
	for id in lobbies:
		out.append({"id": id, "host": s.getLobbyData(id, "host_name"), "members": s.getNumLobbyMembers(id)})
	lobbies_found.emit(out)
	_status("Found %d lobby(s)." % out.size() if not out.is_empty() else "No public lobbies found. Friends-only lobbies are joined through invites.")


func join_steam(id: int) -> void:
	transport = "steam"
	is_host = false
	local_seat.seat = CLIENT_SEAT
	_requested_lobby = id
	_session_key = "steam:%d" % id
	_token = _load_or_make_token()
	var s := SteamBridge.steam()
	if not s.lobby_joined.is_connected(_on_lobby_joined):
		s.lobby_joined.connect(_on_lobby_joined)
	s.joinLobby(id)
	_log("Joining Steam lobby %d." % id)
	_status("Joining Steam lobby…")


func _on_lobby_joined(id: int, _perm: int, _locked: bool, response: int) -> void:
	if is_host or id != _requested_lobby:
		return
	_log("Steam lobby %d answered the join (response %d)." % [id, response])
	if response != SteamBridge.LOBBY_ENTER_SUCCESS:
		local_seat.status_changed.emit("Could not join the lobby (Steam response %d)." % response)
		return
	var s := SteamBridge.steam()
	lobby_id = id
	_steam_port = steam_port_for(id)
	_steam_host_id = s.getLobbyOwner(id)
	if _steam_host_id == s.getSteamID():
		local_seat.status_changed.emit("Could not join: you are the host of this lobby.")
		return
	_connect_steam()


func _connect_steam() -> void:
	if api.multiplayer_peer != null:
		api.multiplayer_peer.close()
	var peer := SteamMultiplayerPeer.new()
	var err := peer.create_client(_steam_host_id, _steam_port)
	_log("Connecting to the host of lobby %d on virtual port %d (attempt %d, result %d)." % [lobby_id, _steam_port,
		_reconnect_attempts + 1, err])
	if err != OK:
		_status("Could not connect to the host over Steam (error %d)." % err)
		_reconnect_timer.start()
		return
	api.multiplayer_peer = peer
	_watchdog.start(STEAM_CONNECT_WATCHDOG)
	_status("Connecting to %s over Steam…" % SteamBridge.name_of(_steam_host_id))


## The session token (and last command sequence) survive a client restart, so a
## crashed or relaunched client can reclaim its seat.
func _load_or_make_token() -> String:
	if _token != "":
		return _token
	var cf := ConfigFile.new()
	cf.load(SESSION_FILE)
	var tok: String = cf.get_value(_session_key, "token", "")
	_seq = int(cf.get_value(_session_key, "seq", 0))
	if tok == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		tok = "%08x%08x%08x" % [rng.randi(), rng.randi(), rng.randi()]
		cf.set_value(_session_key, "token", tok)
		cf.save(SESSION_FILE)
	return tok


func _save_seq() -> void:
	if _session_key == "":
		return
	var cf := ConfigFile.new()
	cf.load(SESSION_FILE)
	cf.set_value(_session_key, "token", _token)
	cf.set_value(_session_key, "seq", _seq)
	cf.save(SESSION_FILE)


# ---------------------------------------------------------------- connection events

func _on_peer_connected(_id: int) -> void:
	if is_host:
		_status("A player connected; waiting for their hello.")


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
		# #53: a saved series' seat stays the saved opponent's (their Steam id and LAN token, their name and deck).
		client_token = ""
		series.client_token = _resume_token
		opponent_ever_joined = false
		guest_ready = false
		guest_cosmetics = {}
		guest_icon = ""
		_status("Your guest left the lobby.")
		_broadcast()
		return
	client_token = ""
	client_steam_id = 0
	series.client_token = ""
	series.seat_ids[CLIENT_SEAT] = 0
	series.names[CLIENT_SEAT] = WAITING_NAME
	opponent_ever_joined = false
	guest_ready = false
	guest_deck_mode = ""
	guest_cosmetics = {}
	guest_icon = ""
	_status("Your guest left the lobby.")
	_broadcast()


func _on_connected() -> void:
	_watchdog.stop()
	_reconnect_attempts = 0
	_awaiting_view = true
	_status("Connected. Identifying…")
	# The guest's chosen name, else the Steam persona (owner, 9 Dec 2026).
	var player_name: String = PlayerProfile.display_name() if transport == "steam" and SteamBridge.available() else "Guest"
	_c2s_hello.rpc_id(1, _token, player_name, _client_log_seq())
	# Owner, 10 Dec 2026 b (#33): this player's table and card back, so the host's board shows them on our half.
	var cos := Customisation.local_cosmetics()
	cos["icon"] = PlayerProfile.icon_id()   # the player icon for the host's lobby seat (card collection, 10 Dec 2026)
	_c2s_cosmetics.rpc_id(1, cos)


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
	_status("Lost connection to the host. Reconnecting…")
	var v := local_seat.last_view.duplicate()
	if not v.is_empty():
		v["net"] = {"paused": true, "message": "Connection to the host was lost. Reconnecting…", "opponent_connected": false}
		local_seat.deliver(v)
	_drop_peer()
	_reconnect_timer.start()


## Owner, 11 Dec 2026: "when you leave an online game then try to join another one it hangs on connecting". Every
## Steam lobby's connection uses its own virtual port, derived from the lobby id (both sides know it), instead of
## port 0 for every game. A socket or connection left over from an earlier game between the same two players (in
## either game, or still lingering in Steam) can then never answer, or swallow, the next game's connection attempt.
static func steam_port_for(id: int) -> int:
	return 1 + posmod(id, STEAM_PORT_SPAN)


## Host: Steam says a member left this lobby (owner, 11 Dec 2026: after leaving a lobby, the "next join hangs"). Their
## Steam connection is closed at once instead of waiting for Steam to notice the link is dead: a stale connection from
## the same player held the host's slot for them, so their next join to this lobby never connected.
func _on_lobby_member_change(lobby: int, changed_id: int, _by: int, state: int) -> void:
	if not is_host or _closed or lobby != lobby_id or not member_gone(state):
		return
	var peer := api.multiplayer_peer as SteamMultiplayerPeer if api != null else null
	if peer == null:
		return
	var pid := peer.get_peer_id_for_steam_id(changed_id)
	if pid <= 0:
		return
	_log("A member left lobby %d; closing their connection (peer %d)." % [lobby_id, pid])
	peer.disconnect_peer(pid, true)
	_on_peer_disconnected(pid)   # the seat or spectator place frees now (a second call later changes nothing)


## True when Steam's lobby member change `state` means the member is gone.
static func member_gone(state: int) -> bool:
	return state & CHAT_MEMBER_GONE != 0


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
		_log("No connection after %d s (status %d); retrying." % [int(STEAM_CONNECT_WATCHDOG),
			peer.get_connection_status() if peer != null else -1])
		if peer != null:
			peer.close()
		api.multiplayer_peer = null
		_reconnect_timer.start()


func _try_reconnect() -> void:
	if is_host or host_gone:
		return
	_reconnect_attempts += 1
	var owner_now_me := false
	if transport == "steam" and SteamBridge.available() and lobby_id != 0:
		# If the host left, Steam hands lobby ownership to us: the series is gone.
		owner_now_me = SteamBridge.steam().getLobbyOwner(lobby_id) == SteamBridge.my_id()
	if owner_now_me or _reconnect_attempts > MAX_RECONNECT_ATTEMPTS:
		host_gone = true
		var v := local_seat.last_view.duplicate()
		v["net"] = {"paused": true, "opponent_connected": false, "host_gone": true,
			"message": "This series has ended."}
		local_seat.deliver(v)
		local_seat.status_changed.emit("Lost connection to the host for good.")
		return
	if transport == "enet":
		var e := _connect_enet()
		if e != "":
			_reconnect_timer.start()
	elif transport == "steam":
		_connect_steam()


## Test hook: drop the client's connection as if the network failed.
func simulate_drop() -> void:
	if api.multiplayer_peer != null:
		api.multiplayer_peer.close()
	# Closing our own peer does not emit server_disconnected locally; run the same path.
	_on_server_disconnected()


func _client_log_seq() -> int:
	return 0 if _client_log.is_empty() else _client_log[-1]["seq"]


# ---------------------------------------------------------------- RPCs

@rpc("any_peer", "call_remote", "reliable")
func _c2s_hello(token: String, player_name: String, have_log_seq: int) -> void:
	if not is_host:
		return
	var sender := api.get_remote_sender_id()
	var steam_id := 0
	if transport == "steam" and api.multiplayer_peer is SteamMultiplayerPeer:
		steam_id = (api.multiplayer_peer as SteamMultiplayerPeer).get_steam_id_for_peer_id(sender)
	if token.length() < 16:
		_s2c_error.rpc_id(sender, "Invalid session token.")
		_kick_later(sender)
		return
	var same_player := token == client_token or (steam_id != 0 and steam_id == client_steam_id)
	if client_token == "":
		# First bind: anyone for a new series; a resumed series accepts only the saved
		# player (same SteamID, or the same persisted session token on LAN).
		if client_steam_id != 0:
			same_player = steam_id == client_steam_id
		elif _resume_token != "":
			same_player = token == _resume_token
		else:
			same_player = true
	if not same_player:
		# A2: seat 1 belongs to (or is reserved for) another player, so this person watches.
		_add_spectator(sender, token, player_name)
		return
	for pid in spectators.keys():
		if spectators[pid]["token"] == token:
			_drop_spectator(pid)   # cannot happen for a real player; never let one token hold both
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
		series.names[CLIENT_SEAT] = player_name.substr(0, 24)
		if series.game != null:
			series.game.players[CLIENT_SEAT]["name"] = series.names[CLIENT_SEAT]
	elif series.game != null:
		series.game.add_log("Connection: %s reconnected; match resumed." % series.names[CLIENT_SEAT])
		Telemetry.net_pause(false)
	_log_sent[CLIENT_SEAT] = have_log_seq if rejoin else 0
	if not rejoin or have_log_seq == 0:
		_log_game_sent[CLIENT_SEAT] = -1
	_s2c_welcome.rpc_id(sender, last_seq[CLIENT_SEAT])
	_status("%s %s." % [series.names[CLIENT_SEAT], "reconnected" if rejoin else "joined"])
	_broadcast()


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
	var v: Dictionary = bytes_to_var(data.decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
	raw_received.append(v.duplicate(true))
	if raw_received.size() > 8:
		raw_received.pop_front()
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
	for pid in spectators.keys():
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
			return ["hosting", {"best_of": int(_cfg.get("best_of", 1)), "lobby_id": lobby_id}]
		if series == null or series.stage == Series.STAGE_OVER:
			return ["online", {}]
		var best := int(series.cfg.get("best_of", 1))
		if not opponent_ever_joined:
			return ["hosting", {"best_of": best, "lobby_id": lobby_id}]
		return ["in_series", {"game": maxi(1, series_game_number(series.game_no, series.stage)), "best_of": best}]
	var v := local_seat.last_view
	if is_spectator or v.is_empty() or host_gone or String(v.get("stage", "")) in [Series.STAGE_OVER, LOBBY_STAGE]:
		return ["online", {}]
	return ["in_series", {"game": maxi(1, series_game_number(int(v.get("game_no", 0)), String(v.get("stage", "")))),
		"best_of": int(v.get("best_of", 1))}]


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
	if series_over():
		# P batch: after the series an absent opponent pauses nothing and needs no message.
		return {"paused": false, "opponent_connected": connected, "message": "",
			"transport": transport, "is_host": seat == HOST_SEAT, "lobby": lobby_id, "claim_in": -1,
			"suspended": host_suspended and seat == CLIENT_SEAT, "spectators": spectator_list(seat)}
	if not connected:
		msg = "Opponent disconnected — match paused, waiting for them to reconnect." if opponent_ever_joined else "Waiting for an opponent to join…"
		if opponent_suspended:
			msg = OPPONENT_SAVED_MESSAGE
	# #7 (owner, 18 Dec 2026): a player who saved and left is gone from the moment the other side hears of it, not only
	# once their connection times out (on Steam that can take a while).
	var host_left := host_suspended and seat == CLIENT_SEAT
	var guest_left := opponent_suspended and seat == HOST_SEAT
	if host_left:
		return {"paused": true, "opponent_connected": false, "message": HOST_SAVED_MESSAGE, "transport": transport, "is_host": false,
			"lobby": lobby_id, "claim_in": -1, "suspended": true, "spectators": spectator_list(seat)}
	if guest_left:
		msg = OPPONENT_SAVED_MESSAGE
	return {"paused": (not connected and opponent_ever_joined) or guest_left, "opponent_saved": guest_left, "opponent_connected": connected, "message": msg if seat == HOST_SEAT else "",
		"transport": transport, "is_host": seat == HOST_SEAT, "lobby": lobby_id,
		"claim_in": claim_seconds_left() if seat == HOST_SEAT and paused else -1,
		"suspended": host_suspended and seat == CLIENT_SEAT,
		"spectators": spectator_list(seat)}


## A2: the spectators as player `seat` sees them: [{"id", "name", "allowed"}] in joining order.
func spectator_list(seat: int) -> Array:
	var out := []
	for pid in spectators.keys():
		var sp: Dictionary = spectators[pid]
		out.append({"id": sp["id"], "name": sp["name"], "allowed": spectator_allow[seat].has(sp["id"])})
	out.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	return out


## J22: every spectator as another spectator sees them in the lobby list: [{"id", "name"}] in
## joining order (no permissions: who lets whom see their cards is the players' business).
func spectator_people() -> Array:
	return spectator_list(HOST_SEAT).map(func(s): return {"id": s["id"], "name": s["name"]})


func _send_view(seat: int) -> void:
	var v := lobby_view(seat) if in_lobby else series.view_for(seat)
	v["net"] = _net_info(seat)
	if seat == HOST_SEAT:
		local_seat.deliver(v)
		return
	if remote_peer == 0:
		return
	var st := _log_delta(v, _log_sent[seat], _log_game_sent[seat])
	_log_sent[seat] = st[0]
	_log_game_sent[seat] = st[1]
	_ship_view(remote_peer, v, "seat %d" % seat)


## Replaces the full match log in `v` by the entries after `since` (the whole log, with
## "log_reset", when the game changed since `game_sent`). Returns [new since, new game_sent].
func _log_delta(v: Dictionary, since: int, game_sent: int) -> Array:
	if not v.has("match"):
		return [since, game_sent]
	var full: Array = v["match"]["log"]
	if game_sent != series.game_no:
		since = 0   # new game (or first bind): send the whole log and tell the client to reset
		v["log_reset"] = true
		game_sent = series.game_no
	var from := since
	var delta: Array = full.filter(func(e): return e["seq"] > from)
	if delta.size() > MAX_LOG_RESEND:
		delta = delta.slice(delta.size() - MAX_LOG_RESEND)
	v["match"]["log"] = delta
	if not full.is_empty():
		since = full[-1]["seq"]
	return [since, game_sent]


func _ship_view(peer: int, v: Dictionary, who: String) -> void:
	var raw := var_to_bytes(v)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.size() > VIEW_SIZE_WARNING:
		push_warning("NetSession: view for %s is %d bytes compressed (Steam limit 512 KB)." % [who, packed.size()])
	_s2c_view.rpc_id(peer, packed, raw.size())


# ---------------------------------------------------------------- spectators (A2, host)

## Seats `peer` as a spectator (or refuses: too many spectators).
func _add_spectator(peer: int, token: String, player_name: String) -> void:
	for pid in spectators.keys():
		if spectators[pid]["token"] == token and pid != peer:
			# The same person reconnected before the old link timed out.
			_drop_spectator(pid, false)
			api.multiplayer_peer.disconnect_peer(pid)
	if spectators.size() >= MAX_SPECTATORS:
		_s2c_error.rpc_id(peer, SPECTATORS_FULL)
		_kick_later(peer)
		return
	var nm := NetChat.clean_name(player_name)
	spectators[peer] = {"id": _next_spec_id, "name": nm, "token": token, "follow": HOST_SEAT,
		"log_sent": 0, "log_game": -1}
	_next_spec_id += 1
	_s2c_spectator.rpc_id(peer, int(spectators[peer]["id"]))
	_status("%s is spectating." % nm)
	system_chat("%s is now spectating." % nm)
	_broadcast()


## Forgets spectator `peer` and every permission given to them (a spectator who comes back starts
## from the default view again).
func _drop_spectator(peer: int, announce: bool = true) -> void:
	if not spectators.has(peer):
		return
	var sp: Dictionary = spectators[peer]
	spectators.erase(peer)
	for s in 2:
		spectator_allow[s].erase(sp["id"])
	_chat_guard.forget(peer)
	if announce:
		system_chat("%s stopped spectating." % sp["name"])


## The peer id of spectator `id`, or 0.
func _spectator_peer(id: int) -> int:
	for pid in spectators.keys():
		if int(spectators[pid]["id"]) == id:
			return pid
	return 0


## Player `seat` allows (`on`) or stops spectator `id` seeing their cards. Allowing also turns the
## spectator to that player's side, so they see what they were let in to see; stopping reverts them
## to the default (redacted) view at once. Returns "" or a player-facing error.
func set_spectator_permission(seat: int, id: int, on: bool) -> String:
	var pid := _spectator_peer(id)
	if pid == 0:
		return "That spectator has left."
	var sp: Dictionary = spectators[pid]
	var had: bool = spectator_allow[seat].has(id)
	if on == had:
		return ""
	if on:
		spectator_allow[seat][id] = true
		sp["follow"] = seat
		system_chat("%s lets %s see their cards." % [series.names[seat], sp["name"]])
	else:
		spectator_allow[seat].erase(id)
		system_chat("%s no longer lets %s see their cards." % [series.names[seat], sp["name"]])
	sp["log_game"] = -1   # private log lines differ between views: resend the whole log
	return ""


## A spectator's command: only choosing whose side to watch; everything else is refused.
func _spectator_command(peer: int, cmd: Dictionary) -> void:
	var bad := sanitize_command(cmd)
	if bad == "" and String(cmd["t"]) == "spectate_follow" and int(cmd.get("who", -1)) in [0, 1]:
		var sp: Dictionary = spectators[peer]
		if int(sp["follow"]) != int(cmd["who"]):
			sp["follow"] = int(cmd["who"])
			sp["log_game"] = -1
		_send_spectator_view(peer)
		return
	_s2c_error.rpc_id(peer, SPECTATOR_REFUSED)


func _send_spectator_view(peer: int) -> void:
	if not spectators.has(peer) or series == null:
		return
	var sp: Dictionary = spectators[peer]
	var seat: int = sp["follow"]
	var allowed: bool = spectator_allow[seat].has(sp["id"])
	var v := series.spectator_view(seat, seat if allowed else -1)
	if in_lobby:
		v = lobby_view(seat)
		v["spectator"] = true
	var away := remote_peer == 0 and opponent_ever_joined and not series_over()
	v["net"] = {"spectator": true, "spec_id": sp["id"], "follow": seat, "allowed": allowed,
		"allowed_by": [spectator_allow[0].has(sp["id"]), spectator_allow[1].has(sp["id"])],
		"paused": away, "opponent_connected": remote_peer != 0, "transport": transport, "is_host": false,
		"lobby": lobby_id, "claim_in": -1, "suspended": host_suspended, "spectator_count": spectators.size(),
		"people": spectator_people(),
		"message": ("%s disconnected. The match is paused until they reconnect." % series.names[CLIENT_SEAT]) if away else ""}
	var st := _log_delta(v, int(sp["log_sent"]), int(sp["log_game"]))
	sp["log_sent"] = st[0]
	sp["log_game"] = st[1]
	_ship_view(peer, v, "spectator %d" % int(sp["id"]))


# ---------------------------------------------------------------- chat (A1)

## Sends a chat message from this session's user. Returns "" or why it was not sent.
func send_chat(text: String) -> String:
	var clean := NetChat.sanitize(text)
	if clean == "":
		return "empty"
	if is_host:
		return _host_chat(0, String(series.names[HOST_SEAT]), "player", HOST_SEAT, clean)
	if api.multiplayer_peer == null or api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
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
		_host_chat(sender, String(spectators[sender]["name"]), "spectator", -1, text, int(spectators[sender]["id"]))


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
	var out := spectators.keys()
	if remote_peer != 0:
		out.append(remote_peer)
	return out


@rpc("authority", "call_remote", "reliable")
func _s2c_chat(e: Dictionary) -> void:
	# Even from the host, only the known fields of the right types are kept, as plain text.
	var role := String(e.get("role", "")) if e.get("role") is String else ""
	if not role in ["player", "spectator", "system", "notice"]:
		return
	var seat: int = int(e.get("seat", -1)) if (e.get("seat") is int or e.get("seat") is float) else -1
	var sid: int = int(e.get("sid", -1)) if role == "spectator" and (e.get("sid") is int or e.get("sid") is float) else -1
	_on_chat({"from": NetChat.clean_name(String(e.get("from", ""))) if role in ["player", "spectator"] else "",
		"role": role, "seat": clampi(seat, -1, 1), "sid": sid, "text": NetChat.sanitize(String(e.get("text", "")))})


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
		return not spectator_allow[HOST_SEAT].is_empty()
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
	elif api.multiplayer_peer != null and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_c2s_cursor.rpc_id(1, pos.x, pos.y)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c2s_cursor(x: float, y: float) -> void:
	if is_host and api.get_remote_sender_id() == remote_peer and remote_peer != 0:
		_relay_cursor(CLIENT_SEAT, Vector2(x, y))


## Host: forwards seat `seat`'s cursor to the spectators it allowed who are watching it, at most
## CursorTrack.MAX_RELAY_HZ times a second.
func _relay_cursor(seat: int, pos: Vector2) -> void:
	if not CursorTrack.valid(pos):
		return
	var now := Time.get_ticks_msec()
	if now - int(_cursor_last[seat]) < int(1000.0 / CursorTrack.MAX_RELAY_HZ):
		return
	_cursor_last[seat] = now
	for pid in spectators.keys():
		var sp: Dictionary = spectators[pid]
		if int(sp["follow"]) == seat and spectator_allow[seat].has(sp["id"]):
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
	if api.multiplayer_peer == null or api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		local_seat.status_changed.emit("Not connected to the host.")
		return
	if _awaiting_view:
		# Just reconnected: the screen may be stale until the host's fresh view arrives.
		local_seat.status_changed.emit("Reconnecting — please wait for the board to refresh.")
		return
	_seq += 1
	if not is_spectator:
		_save_seq()
	_c2s_command.rpc_id(1, _seq, cmd)


## Test hook: resend a command with an explicit (possibly duplicate) sequence number.
func send_raw(seq: int, cmd: Dictionary) -> void:
	_c2s_command.rpc_id(1, seq, cmd)


func _status(text: String) -> void:
	# Every connection step goes to the log too (owner, 9 Dec 2026: joins that hang on "Connecting" left no trace).
	# A cleared status (empty text) is not logged: it filled the log with bare timestamps (11 Dec 2026).
	if text != "":
		_log(text)
	session_status.emit(text)
	if text.begins_with("Could not") or text.begins_with("Lost"):
		local_seat.status_changed.emit(text)
