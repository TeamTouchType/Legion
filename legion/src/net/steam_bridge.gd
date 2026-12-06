class_name SteamBridge
extends RefCounted
## Thin, optional wrapper around the GodotSteam singleton. The game runs without
## Steam (LAN/dev harness); every Steam call goes through here so a missing
## GDExtension, a closed Steam client or a failed init degrades to a clear message
## instead of a crash. Signatures verified against GodotSteam 4.23 (GDExtension).

const INIT_OK := 0
const LOBBY_FRIENDS_ONLY := 1
## Steam's public lobby type. Unused by the game since owner Q1 (6 Dec 2026): every hosted lobby is
## friends-only. Kept for the manual Steam probe (tests/steam/steam_probe.gd).
const LOBBY_PUBLIC := 2
const LOBBY_ENTER_SUCCESS := 1
const LOBBY_GAME_KEY := "legion_game"
const LOBBY_GAME_VALUE := "Legion-v1"
## The App ID lives in the project settings: GodotSteam reads it when it initialises at startup.
## 480 is Valve's Spacewar test app (development only); replace it with the real App ID.
const APP_ID_SETTING := "steam/initialization/app_data/app_id"

static var _tried := false
static var _ok := false
static var _message := "Steam is off for this session. Bot play still works."
static var app_id: int = 480

# ---------------------------------------------------------------- friends and presence (Q2)
## Friends and presence contract (design/ui-feedback-2026-12-06-agent-brief.md): the local player's
## Legion state is published as Steam rich presence; friends() reads it back for every friend.

## The Legion presence states, in the order friends() lists them (then "other_game", "offline").
const PRESENCE_STATES := ["hosting", "in_series", "deck_building", "online"]
## Rich presence keys this game writes (Steam: keys up to 64 bytes, values up to 256, 30 keys at most).
const RP_STATE := "legion_state"
const RP_BEST_OF := "legion_best_of"
const RP_GAME := "legion_game"
const RP_LOBBY := "legion_lobby"
## Steam's own keys: the friends list line (a token from the app's rich presence localisation file,
## docs/steam/rich_presence_localization.vdf; until it is uploaded Steam shows only the game name),
## the "Join Game" command line, and the player group (friends in one lobby are grouped).
const RP_STATUS := "status"
const RP_DISPLAY := "steam_display"
const RP_CONNECT := "connect"
const RP_GROUP := "steam_player_group"
const RP_GROUP_SIZE := "steam_player_group_size"
## Launch argument carried by "connect" (Steam appends it to the command line when it starts the game).
const CONNECT_ARG := "+connect_lobby"
## Steam constants (GodotSteam 4.23): EFriendFlags k_EFriendFlagImmediate, EPersonaState offline.
const FRIEND_FLAG_IMMEDIATE := 4
const PERSONA_OFFLINE := 0
## Valve's Spacewar test App ID (development builds).
const DEV_APP_ID := 480
## A friend's rich presence is requested again at most this often (seconds).
const PRESENCE_REQUEST_EVERY := 30.0

## Dev drivers and tests: when non-empty, friends() returns these (sorted), Steam or not. Each entry
## has the friends() keys; missing ones read as their defaults.
static var fake_friends: Array = []
## Tests: when valid, join_friend calls it with (lobby_id, friend steam id) instead of going through Steam.
static var join_handler: Callable = Callable()
## Tests and dev drivers: when valid, open_invite calls it with (lobby_id) instead of opening Steam's
## invite overlay.
static var invite_handler: Callable = Callable()
## What set_presence last published: {"state", "best_of", "game", "lobby_id"} (kept without Steam too,
## so tests and the session can read it back; Steam is only written when available).
static var presence: Dictionary = {"state": "", "best_of": 0, "game": 0, "lobby_id": 0}
static var _avatars: Dictionary = {}          # steam id -> Texture2D (medium avatar)
static var _presence_asked: Dictionary = {}   # steam id -> seconds of the last requestFriendRichPresence
static var _listeners: Array = []             # Callables told when a friend's state may have changed
static var _notify_pending := false
static var _friend_conns: Array = []         # [signal name, Callable] connected to the Steam singleton


static func steam() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


## Picks up Steam once. GodotSteam initialises it at engine startup (initialize_on_startup),
## before the renderer exists: that is what lets the Steam overlay (invite dialog) hook D3D12 and
## Vulkan when the game is not launched by Steam; a later init only gets an overlay with OpenGL.
## If the startup init did not succeed it is retried here. Callbacks cannot be embedded at startup
## (there is no SceneTree yet), so they are run every frame from here.
static func init() -> void:
	if _tried:
		return
	_tried = true
	app_id = int(ProjectSettings.get_setting(APP_ID_SETTING, 480))
	var s := steam()
	if s == null:
		_message = "Steam integration unavailable: the GodotSteam extension is not loaded on this platform."
		return
	var r: Dictionary = s.get_steam_init_result()
	if int(r.get("status", -1)) != INIT_OK:
		r = s.steamInitEx(app_id, false)
	_ok = int(r.get("status", -1)) == INIT_OK
	if _ok:
		(Engine.get_main_loop() as SceneTree).process_frame.connect(s.run_callbacks)
		_connect_friend_signals(s)
		# Fetch the Steam relay network config now, so a friend's first P2P connection to a lobby does
		# not wait for it (Steamworks: call early when the game will use relayed connections).
		if s.has_method("initRelayNetworkAccess"):
			s.initRelayNetworkAccess()
		_message = ""
		# The persona name is never printed: stdout is also written to the log file on disk.
		print("Steam ready (App ID %d%s)." % [s.getAppID(), ", Spacewar dev ID" if app_id == 480 else ""])
	else:
		_message = "Steam unavailable (%s). Start the Steam client and log in, then restart the game. LAN/hot-seat modes still work." % r.get("verbal", "unknown error")
		print(_message)
	if _ok:
		_log_overlay()


## Logs whether the Steam overlay hooked the renderer (it needs a moment after the first frames).
static func _log_overlay() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(2.0).timeout
	print("Steam overlay %s." % ("available" if steam().isOverlayEnabled() else "NOT available (invites need the overlay)"))


static func available() -> bool:
	return _ok


## Player-facing Steam state: "Logged in as <Persona>" when Steam is up, otherwise why it is not.
## The persona name is read from Steam each time and never kept or written anywhere.
static func describe() -> String:
	if _ok:
		return "Logged in as %s" % persona()
	return _message


## The local player's Steam persona name with its first letter capitalised ("" without Steam).
## For on-screen display only: never store it, log it or send it to telemetry.
static func persona() -> String:
	if not _ok:
		return ""
	return display_name(String(steam().getPersonaName()))


## `n` with its first letter in upper case ("fergmux" -> "Fergmux"); the rest is unchanged.
static func display_name(n: String) -> String:
	return n.substr(0, 1).to_upper() + n.substr(1) if n != "" else n


## The build version from the project settings (application/config/version), e.g. "0.3.7".
static func build_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


static func my_id() -> int:
	return steam().getSteamID() if _ok else 0


static func name_of(steam_id: int) -> String:
	return steam().getFriendPersonaName(steam_id) if _ok else "Player"


## Lobby id from a "+connect_lobby <id>" launch argument (Steam invite while not running).
static func launch_lobby() -> int:
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "+connect_lobby" and i + 1 < args.size():
			return int(args[i + 1])
	return 0


# ---------------------------------------------------------------- friends and presence (Q2)

## Publishes this player's Legion state to Steam friends. `state` is one of PRESENCE_STATES;
## "hosting" reads data `best_of` and `lobby_id`, "in_series" reads `game` and `best_of`. An unknown
## state is published as "online". Without Steam only `presence` is updated.
static func set_presence(state: String, data: Dictionary = {}) -> void:
	if not state in PRESENCE_STATES:
		state = "online"
	presence = {"state": state, "best_of": int(data.get("best_of", 0)), "game": int(data.get("game", 0)),
		"lobby_id": int(data.get("lobby_id", 0)) if state == "hosting" else 0}
	if not _ok:
		return
	var s := steam()
	var keys := presence_keys(state, data)
	for k in keys:
		s.setRichPresence(k, String(keys[k]))   # an empty value deletes the key


## The rich presence key/values for `state` (pure; set_presence writes them). Every key this game
## uses is present, empty where it does not apply, so a previous state's values never linger.
static func presence_keys(state: String, data: Dictionary = {}) -> Dictionary:
	if not state in PRESENCE_STATES:
		state = "online"
	var best := int(data.get("best_of", 0))
	var game := int(data.get("game", 0))
	var lobby := int(data.get("lobby_id", 0))
	var f := {"state": state, "best_of": best, "game": game}
	var k := {RP_STATE: state, RP_BEST_OF: "", RP_GAME: "", RP_LOBBY: "", RP_STATUS: friends_status_text(f),
		RP_DISPLAY: "#Status_" + state, RP_CONNECT: "", RP_GROUP: "", RP_GROUP_SIZE: ""}
	if best > 0 and state in ["hosting", "in_series"]:
		k[RP_BEST_OF] = str(best)
	if state == "in_series" and game > 0:
		k[RP_GAME] = str(game)
	if state == "hosting" and lobby != 0:
		k[RP_LOBBY] = str(lobby)
		k[RP_CONNECT] = "%s %d" % [CONNECT_ARG, lobby]
		k[RP_GROUP] = str(lobby)
		k[RP_GROUP_SIZE] = "2"
	return k


## The player's Steam friends: [{"id", "name", "online", "state", "best_of", "game", "lobby_id",
## "avatar", "app_id"}], hosting first, then in a series, building a deck, online in Legion, elsewhere
## on Steam, offline; by name within each. `state` is a Legion state only for friends running this game
## (same app id); a friend online on Steam but not in Legion is "other_game", one offline (or invisible)
## "offline". `lobby_id` is non-zero only for a friend hosting a lobby we can join. `fake_friends` wins
## when set; without Steam the list is empty. Names are for display only (never logged or stored).
static func friends() -> Array:
	var out: Array = []
	if not fake_friends.is_empty():
		for f in fake_friends:
			out.append(normalised_friend(f))
	elif _ok:
		var s := steam()
		var ours := int(s.getAppID())
		for i in int(s.getFriendCount(FRIEND_FLAG_IMMEDIATE)):
			out.append(_read_friend(s, int(s.getFriendByIndex(i, FRIEND_FLAG_IMMEDIATE)), ours))
	sort_friends(out)
	return out


## `f` with every friends() key present (defaults for the missing ones).
static func normalised_friend(f: Dictionary) -> Dictionary:
	var state := String(f.get("state", "offline"))
	if not (state in PRESENCE_STATES or state in ["other_game", "offline"]):
		state = "offline"
	var online := bool(f.get("online", state != "offline"))
	return {"id": int(f.get("id", 0)), "name": String(f.get("name", "")), "online": online, "state": state,
		"best_of": int(f.get("best_of", 0)), "game": int(f.get("game", 0)),
		"lobby_id": int(f.get("lobby_id", 0)) if state == "hosting" else 0,
		"avatar": f.get("avatar", null) if f.get("avatar", null) is Texture2D else null, "app_id": int(f.get("app_id", 0))}


## Sorts friends() entries in place: by state rank (see friends()), then name (case-insensitive), then id.
static func sort_friends(list: Array) -> void:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := state_rank(String(a.get("state", "offline")))
		var rb := state_rank(String(b.get("state", "offline")))
		if ra != rb:
			return ra < rb
		var c := String(a.get("name", "")).naturalnocasecmp_to(String(b.get("name", "")))
		if c != 0:
			return c < 0
		return int(a.get("id", 0)) < int(b.get("id", 0)))


## Listing rank of a friend state: 0 hosting ... 3 online, 4 other_game, 5 offline.
static func state_rank(state: String) -> int:
	var i := PRESENCE_STATES.find(state)
	if i != -1:
		return i
	return PRESENCE_STATES.size() if state == "other_game" else PRESENCE_STATES.size() + 1


## The status line of friend `f` (a friends() entry): "Hosting · Best of 3", "In a series · Game 2",
## "Building a deck", "Online", "In another game", "Offline".
static func friends_status_text(f: Dictionary) -> String:
	match String(f.get("state", "offline")):
		"hosting":
			var b := int(f.get("best_of", 0))
			return "Hosting · Best of %d" % b if b > 0 else "Hosting"
		"in_series":
			var g := int(f.get("game", 0))
			return "In a series · Game %d" % g if g > 0 else "In a series"
		"deck_building":
			return "Building a deck"
		"online":
			return "Online"
		"other_game":
			# Online on Steam but not in Legion: in some other game, or just online.
			return "In another game" if int(f.get("app_id", 0)) != 0 else "Online"
	return "Offline"


## Joins friend `f`'s lobby (a friends() entry with a non-zero lobby_id) through the game's own join
## path: Steam's join request, as if the player had accepted an invite (main.gd asks first when a series
## is in progress). Returns false when there is nothing to join or no Steam.
static func join_friend(f: Dictionary) -> bool:
	var lobby := int(f.get("lobby_id", 0))
	if lobby == 0:
		return false
	if join_handler.is_valid():
		join_handler.call(lobby, int(f.get("id", 0)))
		return true
	if not _ok:
		return false
	steam().join_requested.emit(lobby, int(f.get("id", 0)))
	return true


## Opens Steam's invite dialog for lobby `lobby_id` (the Host Game screen's Open Seat): the player picks
## a friend in the overlay and stays where they are. Returns false without a lobby or Steam.
static func open_invite(lobby_id: int) -> bool:
	if lobby_id == 0:
		return false
	if invite_handler.is_valid():
		invite_handler.call(lobby_id)
		return true
	if not _ok:
		return false
	steam().activateGameOverlayInviteDialog(lobby_id)
	return true


## The medium Steam avatar of player `steam_id` (a friend or this player), or null without Steam, for
## id 0, or while Steam is still loading it.
static func avatar_of(steam_id: int) -> Texture2D:
	if not _ok or steam_id == 0:
		return null
	return _avatar(steam(), steam_id)


## Calls `cb` (no arguments) when a friend's state, presence or avatar may have changed (coalesced to at
## most one call per 0.25 s). A callable whose object was freed is dropped. No-op without Steam.
static func on_friends_changed(cb: Callable) -> void:
	if not _listeners.has(cb):
		_listeners.append(cb)


static func off_friends_changed(cb: Callable) -> void:
	_listeners.erase(cb)


## One friend as Steam sees them now.
static func _read_friend(s: Object, id: int, ours: int) -> Dictionary:
	var f := {"id": id, "name": display_name(String(s.getFriendPersonaName(id))), "online": false, "state": "offline",
		"best_of": 0, "game": 0, "lobby_id": 0, "avatar": _avatar(s, id), "app_id": 0}
	if int(s.getFriendPersonaState(id)) == PERSONA_OFFLINE:
		return f
	f["online"] = true
	var played = s.getFriendGamePlayed(id)
	var gp: Dictionary = played if played is Dictionary else {}
	var app := int(gp.get("id", 0))
	f["app_id"] = app
	if app == 0 or app != ours:
		f["state"] = "other_game"
		return f
	_ask_presence(s, id)
	var st := String(s.getFriendRichPresence(id, RP_STATE))
	if st == "" and ours == DEV_APP_ID:
		# Valve's shared Spacewar ID: other developers' games run under it too, so only a friend who
		# published a Legion state is in Legion.
		f["state"] = "other_game"
		return f
	f["state"] = st if st in PRESENCE_STATES else "online"
	f["best_of"] = int(String(s.getFriendRichPresence(id, RP_BEST_OF)))
	f["game"] = int(String(s.getFriendRichPresence(id, RP_GAME)))
	if f["state"] == "hosting":
		# The lobby Steam reports the friend in (set for lobbies we may join), else the published one.
		var lobby := int(gp.get("lobby", 0))
		f["lobby_id"] = lobby if lobby != 0 else int(String(s.getFriendRichPresence(id, RP_LOBBY)))
	return f


## Asks Steam for friend `id`'s rich presence, at most every PRESENCE_REQUEST_EVERY seconds.
static func _ask_presence(s: Object, id: int) -> void:
	var now := float(Time.get_ticks_msec()) / 1000.0
	if _presence_asked.has(id) and now - float(_presence_asked[id]) < PRESENCE_REQUEST_EVERY:
		return
	_presence_asked[id] = now
	s.requestFriendRichPresence(id)


## Friend `id`'s medium (64 px) avatar, or null while Steam is still loading it (avatar_image_loaded
## then drops the cache entry and notifies the listeners).
static func _avatar(s: Object, id: int) -> Texture2D:
	if _avatars.has(id):
		return _avatars[id]
	var handle := int(s.getMediumFriendAvatar(id))
	if handle <= 0:
		return null
	var sz: Dictionary = s.getImageSize(handle)
	var rgba: Dictionary = s.getImageRGBA(handle)
	var w := int(sz.get("width", 0))
	var h := int(sz.get("height", 0))
	var buf: PackedByteArray = rgba.get("buffer", PackedByteArray())
	if not bool(rgba.get("success", false)) or w <= 0 or h <= 0 or buf.size() != w * h * 4:
		return null
	var tex := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, buf))
	_avatars[id] = tex
	return tex


## Steam friend events: listeners are told (coalesced); "Join Game" on a friend's rich presence
## becomes the same join request as an accepted invite.
static func _connect_friend_signals(s: Object) -> void:
	_friend_conns = [
		["persona_state_change", func(_id: int, _flags: int): _changed()],
		["friend_rich_presence_update", func(_id: int, _app: int): _changed()],
		["avatar_image_loaded", func(id: int, _i: int, _w: int, _h: int):
			_avatars.erase(id)
			_changed()],
		["join_game_requested", func(user: int, cmd: String):
			var lobby := connect_lobby(cmd)
			if lobby != 0:
				s.join_requested.emit(lobby, user)],
	]
	for c in _friend_conns:
		s.connect(String(c[0]), c[1])


## Called when the game quits (main.gd): disconnects this script's lambdas from the Steam singleton and
## drops the avatar textures and listeners. Without it the singleton outlives the script's lambdas and
## the textures outlive the renderer, and the game crashed on quit (6 Dec 2026).
static func shutdown() -> void:
	var s := steam() if _ok else null
	if s != null:
		for c in _friend_conns:
			if s.is_connected(String(c[0]), c[1]):
				s.disconnect(String(c[0]), c[1])
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.process_frame.is_connected(s.run_callbacks):
			tree.process_frame.disconnect(s.run_callbacks)
	_friend_conns.clear()
	_avatars.clear()
	_listeners.clear()


## The lobby id in a "connect" string ("+connect_lobby <id>"), or 0.
static func connect_lobby(connect: String) -> int:
	var parts := connect.strip_edges().split(" ", false)
	for i in parts.size():
		if parts[i] == CONNECT_ARG and i + 1 < parts.size() and parts[i + 1].is_valid_int():
			return int(parts[i + 1])
	return 0


static func _changed() -> void:
	if _notify_pending:
		return
	_notify_pending = true
	await (Engine.get_main_loop() as SceneTree).create_timer(0.25).timeout
	_notify_pending = false
	for cb in _listeners.duplicate():
		if (cb as Callable).is_valid():
			(cb as Callable).call()
		else:
			_listeners.erase(cb)
