class_name SessionLauncher
extends RefCounted
## Starts and owns the live play session under the Main scene: the LocalHost (bot, campaign, tutorial) or
## NetSession (Steam; LAN while NetSession.lan_enabled) and the GameScreen attached to the local seat. All nodes are added to `root` (Main) so they inherit its theme; Main
## clears the previous screens before calling a `start_*` method.

## The game screen asked to go back to the menu (may need a "leave online series?" confirm).
signal menu_requested
## The game screen already confirmed leaving; go straight back to the menu.
signal leave_requested
## The lobby session (Host Game screen, owner 6 Dec 2026) changed: a guest joined, left or readied, the
## host's settings changed, or the host closed it (NetSession.lobby_state()).
signal lobby_changed
## The series result's Try again was pressed (owner, 14 Dec 2026, #18): Main takes the player back to the lobby the
## series came from (back_to_lobby for an online series).
signal retry_requested
## A guest's lobby session received its first series view (the host started, or the host was never a
## lobby: a resumed series): time for the game screen (attach_net_screen).
signal lobby_series_started

## Meta key marking a NetSession whose lobby signals are already forwarded (_watch_lobby).
const LOBBY_WATCHED := &"lobby_watched"

## Host of the local play session.
var local_host: LocalHost
## Network session.
var net: NetSession
## The game screen of the running match.
var screen: GameScreen

var _root: Control
var _options: SessionOptions


func _init(root: Control, options: SessionOptions) -> void:
	_root = root
	_options = options


## Frees every session node (screen, host, network session) and forgets them. With
## `keep_net` the network session stays (a lobby moving on to its game screen).
func clear(keep_net: bool = false) -> void:
	# The network session closes now (its connection, Steam lobby and presence), not when it is freed at the end of
	# the frame: a session opened in the same frame (an invite accepted during a series, a new lobby) must never find
	# the old connection still open (owner, 11 Dec 2026: leaving a game then joining another hung on "Connecting").
	if not keep_net and net != null and is_instance_valid(net):
		net.close()
	for n in [screen, local_host] + ([] if keep_net else [net]):
		if n != null and is_instance_valid(n):
			n.queue_free()
	screen = null
	local_host = null
	if not keep_net:
		net = null


## True while an online (LAN/Steam) session is connected or connecting.
func has_active_net() -> bool:
	return net != null and is_instance_valid(net) and net.is_active()


# ---------------------------------------------------------------- local

## A series whose both seats a dev driver or perf probe drives from a script (no mode, no bot, no seat switching).
func start_scripted(cfg: Dictionary) -> void:
	_start_local_host(cfg)


## Series against the bot: you are seat 0, the BotPlayer drives seat 1 (a random Structure deck,
## or J24: the deck you choose for it after yours when "Choose the bot's deck" is on).
## Your seat carries your profile name (owner, 9 Dec 2026).
func start_bot(cfg: Dictionary) -> void:
	cfg["names"] = [PlayerProfile.display_name(), "Bot"]
	cfg["mode"] = "bot"
	cfg["bot_deck_pick"] = _options.bot_deck_pick(cfg)
	_start_local_host(cfg)
	var bot := BotPlayer.new()
	local_host.add_child(bot)
	bot.start(local_host, 1, screen)


## Campaign (owner, 8 Dec 2026): one room of a run (CampaignRun.series_config): the run's draft, a fight or a
## rest. The player is seat 0; in a fight the BotPlayer plays the encounter deck (seat 1). Returns the Series.
## Your seat carries your profile name (owner, 9 Dec 2026).
func start_campaign_room(cfg: Dictionary) -> Series:
	var names: Array = (cfg.get("names", ["Player", "Bot"]) as Array).duplicate()
	names[0] = PlayerProfile.display_name()
	cfg["names"] = names
	_start_local_host(cfg)
	if String(cfg.get("campaign_room", {}).get("kind", "")) == "combat":
		var bot := BotPlayer.new()
		local_host.add_child(bot)
		bot.start(local_host, 1, screen)
	return local_host.series


## Guided tutorial (F03-15): a TutorialHost runs the scripted lesson; the game screen and its
## TutorialOverlay are rebuilt for every lesson (start, restart, next lesson).
func start_tutorial(lesson: int = 0) -> void:
	var host := TutorialHost.new()
	local_host = host
	_root.add_child(host)
	host.lesson_loaded.connect(func(_i): _tutorial_screen(host))
	host.start({"lesson": lesson})


func _tutorial_screen(host: TutorialHost) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
	_new_screen()
	TutorialOverlay.attach_to(screen, host)
	screen.attach(host.seats[0])


func _start_local_host(cfg: Dictionary) -> void:
	local_host = LocalHost.new()
	_root.add_child(local_host)
	local_host.start(cfg)
	_new_screen()
	screen.attach(local_host.seats[0])


# ---------------------------------------------------------------- network

## Hosts a LAN (ENet) series on `port`; a failure is shown as the seat's status.
func start_lan_host(port: int, cfg: Dictionary) -> void:
	cfg["mode"] = "lan"
	_new_net()
	_attach_net(net.host_enet(port, cfg))


## Joins a LAN (ENet) series at `host`:`port`; a failure is shown as the seat's status.
func start_lan_join(host: String, port: int) -> void:
	_new_net()
	_attach_net(net.join_enet(host, port))


## Hosts a Steam lobby with `cfg` (the menu options when empty). Steam must be available.
func start_steam_host(cfg: Dictionary) -> void:
	_new_net()
	var hc: Dictionary = cfg if not cfg.is_empty() else _options.series.duplicate(true)
	hc["mode"] = "steam"
	net.host_steam(hc)
	_attach_net()


## Joins Steam lobby `lobby_id` (invite, launch argument or a friend's lobby from Join Game).
func join_steam_lobby(lobby_id: int) -> void:
	_new_net()
	_attach_net()
	net.join_steam(lobby_id)


# ---------------------------------------------------------------- lobby (Host Game screen, owner 6 Dec 2026)

## Opens the host's friends-only Steam lobby with `cfg`, holding the series until start_lobby_series
## (NetSession lobby). No game screen: the host stays on the Host Game screen. Replaces any lobby open.
func open_host_lobby(cfg: Dictionary) -> void:
	close_lobby()
	_new_net()
	cfg["mode"] = "steam"
	_watch_lobby()
	net.host_steam(cfg, true)


## The same lobby over ENet on `port` (tests and dev drivers). Returns "" or why it failed.
func open_host_lobby_enet(port: int, cfg: Dictionary) -> String:
	close_lobby()
	_new_net()
	cfg["mode"] = "lan"
	_watch_lobby()
	return net.host_enet(port, cfg, true)


## Joins Steam lobby `lobby_id` as a guest without a game screen: the guest sees the host's lobby on the
## Host Game screen until the series starts (lobby_series_started).
func join_lobby_steam(lobby_id: int) -> void:
	close_lobby()
	_new_net()
	_watch_lobby()
	net.join_steam(lobby_id)


## The same guest join over ENet (tests and dev drivers). Returns "" or why it failed.
func join_lobby_enet(host: String, port: int) -> String:
	close_lobby()
	_new_net()
	_watch_lobby()
	return net.join_enet(host, port)


## True while a network session lives without a game screen (a lobby, host or guest).
func has_lobby() -> bool:
	return net != null and is_instance_valid(net) and (screen == null or not is_instance_valid(screen))


## Leaves the lobby: frees its session (NetSession leaves the Steam lobby and sets presence "online").
func close_lobby() -> void:
	if has_lobby():
		net.close()
		net.queue_free()
		net = null


## Host: starts the lobby's series and shows its game screen. Returns "" or why not (the lobby stays).
func start_lobby_series() -> String:
	if not has_lobby() or not net.is_host:
		return "There is no lobby to start."
	var err := net.start_lobby_series()
	if err == "":
		attach_net_screen()
	return err


## A game screen on the live network session's seat (its latest view is shown at once).
func attach_net_screen() -> void:
	_new_screen()
	screen.attach(net.local_seat)


func _watch_lobby() -> void:
	var n := net
	if n.has_meta(LOBBY_WATCHED):
		return   # once per session (#18: Try again returns to the lobby on the same session)
	n.set_meta(LOBBY_WATCHED, true)
	n.lobby_changed.connect(func(): if n == net: lobby_changed.emit())
	n.local_seat.view_changed.connect(func(v: Dictionary):
		# A finished series' view is no start (#18: a guest waiting after Try again, while the host still shows the result).
		if n == net and not n.is_host and has_lobby() \
				and not (String(v.get("stage", "")) in [NetSession.LOBBY_STAGE, Series.STAGE_OVER]):
			lobby_series_started.emit())


## Try again after an online series (owner, 14 Dec 2026, #18: "puts you back into the lobby ... this should apply to
## multiplayer"): the game screen goes and the network session stays, as a lobby again (has_lobby). The host reopens its
## lobby on the same connection (NetSession.reopen_lobby: the opponent keeps the seat when still there, else it is open);
## the guest waits for that lobby (NetSession.await_lobby; it arrives when the host presses Try again too, and a host who
## leaves instead ends the wait as a closed lobby). Returns "host", "guest", or "" when there is no lobby to go back to
## (no online session, a spectator, the host gone): Main then opens a new lobby (or the menu).
func back_to_lobby() -> String:
	if net == null or not is_instance_valid(net) or net.is_spectator or not net.series_over():
		return ""
	var role := ""
	if net.is_host:
		if net.reopen_lobby():
			role = "host"
	elif net.await_lobby():
		role = "guest"
	if role == "":
		return ""
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
	screen = null
	_watch_lobby()
	return role


func _new_net() -> void:
	net = NetSession.new()
	_root.add_child(net)


func _attach_net(err: String = "") -> void:
	_new_screen()
	screen.attach(net.local_seat)
	if err != "":
		net.local_seat.status_changed.emit(err)


func _new_screen() -> void:
	PlayerProgress.mark_played()   # F04-09: any game or tutorial screen means this profile has played
	screen = GameScreen.new()
	_root.add_child(screen)
	screen.back_to_menu.connect(menu_requested.emit)
	screen.leave_to_menu.connect(leave_requested.emit)
	screen.try_again_requested.connect(retry_requested.emit)
