class_name SteamBridge
extends RefCounted
## Thin, optional wrapper around the GodotSteam singleton. The game runs without
## Steam (LAN/dev harness); every Steam call goes through here so a missing
## GDExtension, a closed Steam client or a failed init degrades to a clear message
## instead of a crash. Signatures verified against GodotSteam 4.23 (GDExtension).

const INIT_OK := 0
const LOBBY_FRIENDS_ONLY := 1
const LOBBY_ENTER_SUCCESS := 1
const LOBBY_GAME_KEY := "legion_game"
const LOBBY_GAME_VALUE := "Legion-v1"
## The App ID lives in the project settings: GodotSteam reads it when it initialises at startup.
const APP_ID_SETTING := "steam/initialization/app_data/app_id"
## Valve's Spacewar test app, shared by every developer (development builds only).
const DEV_APP_ID := 480

static var _tried := false
static var _ok := false
## The player-facing notice when Steam is not running (owner, 7 Dec 2026: short; the reason goes to the log).
const OFF_NOTICE := "Steam is off"
static var _message := OFF_NOTICE
static var app_id: int = DEV_APP_ID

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
## The random id of the host's game on the local network (NetSession.lan_session): Join Game lists a host seen both ways
## once.
const RP_LAN := "legion_lan"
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
## A friend's rich presence is requested again at most this often (seconds). Steam pushes the presence
## of friends in the same game by itself; the request is a backstop (Steam rate-limits it per friend).
const PRESENCE_REQUEST_EVERY := 10.0
## G6 (owner, 7 Dec 2026): while a friends list is shown (a listener is registered) friends() is read
## again this often (seconds) and the listeners are told when anything a row shows changed, so a list
## opened before a friend started hosting picks up their lobby even if a Steam callback was missed.
const FRIENDS_POLL_EVERY := 3.0
## The most friends read_friends reads, far more than a Steam friends list holds. Owner, 8 Dec 2026: the
## game froze when Steam answered getFriendCount with a count far past the real list.
const MAX_FRIENDS := 3000

# Hooks for tests and dev drivers. The game never sets them.
## When not empty, friends() returns these (sorted), Steam or not; keys an entry lacks read as their defaults.
static var fake_friends: Array = []
## When valid, join_friend calls it with (lobby_id, friend steam id) instead of going through Steam.
static var join_handler: Callable = Callable()
## When valid, open_invite calls it with (lobby_id) instead of opening Steam's invite overlay.
static var invite_handler: Callable = Callable()

## What set_presence last published: {"state", "best_of", "game", "lobby_id"} (kept without Steam too,
## so tests and the session can read it back; Steam is only written when available).
static var presence: Dictionary = {"state": "", "best_of": 0, "game": 0, "lobby_id": 0}
static var _avatars: Dictionary = {}          # steam id -> Texture2D (medium avatar)
static var _presence_asked: Dictionary = {}   # steam id -> seconds of the last requestFriendRichPresence
static var _listeners: Array = []             # Callables told when a friend's state may have changed
static var _notify_pending := false
static var _friend_conns: Array = []         # [signal name, Callable] connected to the Steam singleton
static var _polling := false                  # the friends poll loop runs (Steam only)
static var _poll_sig: Array = []              # friends_signature() of the last poll
## G6: the network session that owns the presence (instance id; 0 = none) and what it published
## ([state, data]). While it is "hosting" or "in_series", set_presence (the menus' "online", the deck
## builder's "deck_building") cannot replace it, and only the owner's release puts "online" back, so an
## older session freed late never wipes a newer session's lobby.
static var _owner_id: int = 0
static var _owned: Array = []
## G6: the hosting sessions waiting for Steam's createLobby answer, oldest first (Callables taking
## (connect, lobby_id)). Steam answers asynchronously; a session closed or freed before the answer (the
## Host Game screen opened and left at once) would otherwise leave the player alone in an orphan lobby,
## which Steam's game info can keep reporting to friends instead of the real one.
static var _lobby_waiters: Array = []


static func steam() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


## Picks up Steam once. GodotSteam initialises it at engine startup (initialize_on_startup),
## before the renderer exists: that is what lets the Steam overlay (invite dialog) hook D3D12 and
## Vulkan when the game is not launched by Steam; a later init only gets an overlay with OpenGL.
## If the startup init did not succeed it is retried here. Callbacks cannot be embedded at startup
## (there is no SceneTree yet), so they are run every frame from here.
## An automated run stays off Steam, which belongs to the person at the computer; the few scripts that check the real
## thing pass `live`.
static func init(live: bool = false) -> void:
	if _tried:
		return
	if RunMode.automated() and not live:
		_message = OFF_NOTICE
		return
	_tried = true
	app_id = int(ProjectSettings.get_setting(APP_ID_SETTING, DEV_APP_ID))
	var s := steam()
	if s == null:
		_message = OFF_NOTICE
		print("Steam integration unavailable: the GodotSteam extension is not loaded on this platform.")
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
		print("Steam ready (App ID %d%s)." % [s.getAppID(), ", Spacewar dev ID" if app_id == DEV_APP_ID else ""])
	else:
		_message = OFF_NOTICE
		print("Steam unavailable (%s). Start the Steam client and log in, then restart the game." % r.get("verbal", "unknown error"))
	if _ok:
		_log_overlay()


## Logs whether the Steam overlay hooked the renderer (it needs a moment after the first frames), 2 s from now.
static func _log_overlay() -> void:
	(Engine.get_main_loop() as SceneTree).create_timer(2.0).timeout.connect(_print_overlay)


static func _print_overlay() -> void:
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
		if args[i] == CONNECT_ARG and i + 1 < args.size():
			return int(args[i + 1])
	return 0


# ---------------------------------------------------------------- friends and presence (Q2)

## Publishes this player's Legion state to Steam friends (menus and screens: "online", "deck_building").
## `state` is one of PRESENCE_STATES; "hosting" reads data `best_of` and `lobby_id`, "in_series" reads
## `game` and `best_of`. An unknown state is published as "online". While a live network session holds
## "hosting" or "in_series" (session_presence) its presence is kept instead (G6: the main menu rebuilt
## under an open lobby published "online" and friends lost the lobby). Without Steam only `presence`
## is updated.
static func set_presence(state: String, data: Dictionary = {}) -> void:
	if session_holds_presence():
		_publish(String(_owned[0]), _owned[1])
		return
	_publish(state, data)


## A network session (`owner`, a NetSession) publishes its presence (NetSession.presence_now()) and
## becomes the presence owner, replacing any older session.
static func session_presence(owner: Object, state: String, data: Dictionary = {}) -> void:
	_owner_id = owner.get_instance_id() if owner != null else 0
	_owned = [state if state in PRESENCE_STATES else "online", data.duplicate()]
	_publish(String(_owned[0]), _owned[1])


## Session `owner` ended (NetSession.close): if it still owns the presence, the presence goes back to
## "online" (unless it already was). A session that no longer owns it (a newer one published since)
## changes nothing. Returns true when it was the owner.
static func release_session_presence(owner: Object) -> bool:
	if owner == null or owner.get_instance_id() != _owner_id:
		return false
	var was := String(_owned[0]) if not _owned.is_empty() else "online"
	_owner_id = 0
	_owned = []
	if was != "online":
		_publish("online")
	return true


## True when `owner` is the session owning the presence.
static func owns_presence(owner: Object) -> bool:
	return owner != null and _owner_id != 0 and owner.get_instance_id() == _owner_id


## True while a live session holds "hosting" or "in_series" (set_presence keeps it).
static func session_holds_presence() -> bool:
	if _owner_id == 0:
		return false
	if not is_instance_id_valid(_owner_id):
		_owner_id = 0   # freed without closing: it holds nothing any more
		_owned = []
		return false
	return not _owned.is_empty() and String(_owned[0]) in ["hosting", "in_series"]


static func _publish(state: String, data: Dictionary = {}) -> void:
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
	var k := {RP_STATE: state, RP_BEST_OF: "", RP_GAME: "", RP_LOBBY: "", RP_LAN: "", RP_STATUS: friends_status_text(f),
		RP_DISPLAY: "#Status_" + state, RP_CONNECT: "", RP_GROUP: "", RP_GROUP_SIZE: ""}
	if state in ["hosting", "in_series"]:
		k[RP_BEST_OF] = str(best) if best > 0 else ""
		k[RP_LAN] = String(data.get("lan", ""))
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
		out = read_friends(s, int(s.getAppID()))
	sort_friends(out)
	return out


## Every friend Steam lists (`s`: the Steam singleton or a test double), unsorted; `ours`: this game's app id.
## Owner, 8 Dec 2026 (the game froze in the menu): Steam's count is not trusted. Nothing is read while
## Steam is not logged on, at most MAX_FRIENDS are read, and the list ends at the first invalid id (0,
## what getFriendByIndex answers past the end of the real list).
static func read_friends(s: Object, ours: int) -> Array:
	var out: Array = []
	if s.has_method("loggedOn") and not bool(s.loggedOn()):
		return out
	var count := clampi(int(s.getFriendCount(FRIEND_FLAG_IMMEDIATE)), 0, MAX_FRIENDS)
	for i in count:
		var id := int(s.getFriendByIndex(i, FRIEND_FLAG_IMMEDIATE))
		if id == 0:
			break
		out.append(read_friend(s, id, ours))
	return out


## `f` with every friends() key present (defaults for the missing ones).
static func normalised_friend(f: Dictionary) -> Dictionary:
	var state := String(f.get("state", "offline"))
	if not (state in PRESENCE_STATES or state in ["other_game", "offline"]):
		state = "offline"
	var online := bool(f.get("online", state != "offline"))
	return {"id": int(f.get("id", 0)), "name": String(f.get("name", "")), "online": online, "state": state,
		"best_of": int(f.get("best_of", 0)), "game": int(f.get("game", 0)),
		"lobby_id": int(f.get("lobby_id", 0)) if state == "hosting" else 0, "lan_session": String(f.get("lan_session", "")),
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
## most one call per 0.25 s), and (G6) when a poll every FRIENDS_POLL_EVERY seconds finds a change. A
## callable whose object was freed is dropped. Without Steam it is never called.
static func on_friends_changed(cb: Callable) -> void:
	if not _listeners.has(cb):
		_listeners.append(cb)
	@warning_ignore("missing_await")   # fire and forget: the poll loop runs while someone listens
	_start_poll()


static func off_friends_changed(cb: Callable) -> void:
	_listeners.erase(cb)


## What a friends list row shows of each friend in `list` (friends() entries), for change detection:
## [id, name, online, state, best_of, game, lobby_id, lan_session] per friend, in order (avatars are left out: their
## own Steam callback refreshes them).
static func friends_signature(list: Array) -> Array:
	var out: Array = []
	for f in list:
		out.append([int(f.get("id", 0)), String(f.get("name", "")), bool(f.get("online", false)), String(f.get("state", "")),
			int(f.get("best_of", 0)), int(f.get("game", 0)), int(f.get("lobby_id", 0)), String(f.get("lan_session", ""))])
	return out


## G6: reads friends() again and tells the listeners when a row would change (a friend started or
## stopped hosting, moved to another lobby, went on or off line). Returns true on a change. The friends
## poll calls it; tests call it directly with `fake_friends`.
static func poll_friends() -> bool:
	var sig := friends_signature(friends())
	if sig == _poll_sig:
		return false
	_poll_sig = sig
	_tell_listeners()
	return true


## Runs poll_friends every FRIENDS_POLL_EVERY seconds while someone listens (Steam only).
static func _start_poll() -> void:
	if _polling or not _ok:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_polling = true
	_poll_sig = friends_signature(friends())
	while _ok and not _listeners.is_empty():
		await tree.create_timer(FRIENDS_POLL_EVERY).timeout
		if _listeners.is_empty():
			break
		poll_friends()
	_polling = false


## One friend as Steam sees them now (`s`: the Steam singleton, or a test double with the same methods;
## `ours`: this game's app id).
## G6 (owner, 7 Dec 2026): a hosting friend's lobby is the one they publish (legion_lobby, set only while
## they host and cleared otherwise). Steam's own game info lobby is used only when nothing is published
## (older builds): it can still name the lobby of the series just played, and a friend then saw (or
## joined) that old, empty lobby instead of the new one.
static func read_friend(s: Object, id: int, ours: int) -> Dictionary:
	var f := {"id": id, "name": display_name(String(s.getFriendPersonaName(id))), "online": false, "state": "offline",
		"best_of": 0, "game": 0, "lobby_id": 0, "lan_session": "", "avatar": _avatar(s, id), "app_id": 0}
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
	f["lan_session"] = String(s.getFriendRichPresence(id, RP_LAN))
	if f["state"] == "hosting":
		var published := String(s.getFriendRichPresence(id, RP_LOBBY))
		f["lobby_id"] = int(published) if published.is_valid_int() and int(published) > 0 else int(gp.get("lobby", 0))
	return f


## A hosting session asks Steam for a friends-only lobby of `max_members`; `cb(connect, lobby_id)` gets
## Steam's answer. If `cb` is gone by then (its session was freed) the new lobby is left at once.
static func create_lobby(cb: Callable, max_members: int) -> void:
	_lobby_waiters.append(cb)
	steam().createLobby(LOBBY_FRIENDS_ONLY, max_members)


## Steam answered a createLobby (`s`: the Steam singleton or a test double with leaveLobby): the oldest
## waiting session gets it, or the lobby is left when that session is gone. An answer nobody here asked
## for (the manual Steam probe) is left alone.
static func lobby_created(s: Object, result: int, lobby_id: int) -> void:
	if _lobby_waiters.is_empty():
		return
	var cb: Callable = _lobby_waiters.pop_front()
	if cb.is_valid():
		cb.call(result, lobby_id)
	elif result == 1 and lobby_id != 0:
		s.leaveLobby(lobby_id)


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
		["lobby_created", func(result: int, lobby: int): lobby_created(s, result, lobby)],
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
	_listeners.clear()   # also ends the friends poll after its current wait


## Tests: forgets the presence owner, the waiting lobby requests, the friends poll snapshot and the
## listeners (the published `presence` stays; set it with set_presence).
static func reset_session_state() -> void:
	_owner_id = 0
	_owned = []
	_lobby_waiters.clear()
	_poll_sig = []
	_listeners.clear()


## The lobby id in a "connect" string ("+connect_lobby <id>"), or 0.
static func connect_lobby(connect_str: String) -> int:
	var parts := connect_str.strip_edges().split(" ", false)
	for i in parts.size():
		if parts[i] == CONNECT_ARG and i + 1 < parts.size() and parts[i + 1].is_valid_int():
			return int(parts[i + 1])
	return 0


static func _changed() -> void:
	if _notify_pending:
		return
	_notify_pending = true
	(Engine.get_main_loop() as SceneTree).create_timer(0.25).timeout.connect(_flush_changed)


static func _flush_changed() -> void:
	_notify_pending = false
	_tell_listeners()


## Calls every listener and drops those whose object was freed.
static func _tell_listeners() -> void:
	for cb in _listeners.duplicate():
		if (cb as Callable).is_valid():
			(cb as Callable).call()
		else:
			_listeners.erase(cb)
