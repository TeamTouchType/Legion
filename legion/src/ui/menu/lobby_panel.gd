class_name LobbyPanel
extends MenuLeaf
## The Host Game page's panel "Lobby" (host-game.png): Best of and the deck mode, the two seats (the host at the left, the
## open seat or the guest at the right) and the start button. It shows the lobby session's state (`show_state`) and says
## what the player pressed; Main's LobbyFlow runs the session.
##
##   host    the Open Seat invites over Steam and becomes the guest once they join; Start duel waits for a ready guest; the
##           LAN switch also opens the game on the local network
##   guest   the host's Best of (read-only), the player's own deck mode, Ready up / Unready
##   resume  the host's lobby of a saved multiplayer series: its settings locked, the saved opponent's seat, the score
##           between the seats, Resume series

## The open seat was pressed (host, over Steam).
signal invite_pressed
## Start duel or Resume series was pressed (host).
signal start_pressed
## Ready up (`on`) or Unready was pressed (guest).
signal ready_toggled(on: bool)
## The LAN switch was changed (host).
signal lan_toggled(on: bool)
## Something to tell the player at the foot of the page.
signal notice(text: String)

const START_TEXT := "Start duel"
const RESUME_TEXT := "Resume series"
## A friend who joins the lobby of a saved series that is not theirs (%s: the saved opponent).
const RESUME_SPECTATOR_TEXT := "This lobby resumes a saved series with %s. You can watch."
## The saved opponent's seat while they are away: a press invites.
const RESUME_INVITE := "Invite"
const SCORE_PX := 26
## A seat that cannot be filled (neither Steam nor the local network is open): GiltButton's disabled fade.
const CLOSED_ALPHA := 0.42

## "host" or "guest".
var role := "host"
## The saved series this lobby resumes (a SeriesStore.list() entry with its "deck_modes"), else {}.
var resume: Dictionary = {}
## The last state shown.
var state := LobbyState.new()
var rows: SeriesRows
var host_seat: GiltSeat
## The seat at the right: the open seat or the guest.
var seat: GiltSeat
var button: GiltButton
var _options: SessionOptions
var _versus: Label


## `keep_choice`: the deck mode chosen before stays (Try again after a series).
func _init(options: SessionOptions, p_role: String = "host", p_resume: Dictionary = {}, keep_choice: bool = false) -> void:
	super()
	dress("host_online")
	role = p_role
	resume = p_resume
	_options = options
	body.add_theme_constant_override("separation", SeriesRows.GAP)
	rows = SeriesRows.new(options, keep_choice)
	body.add_child(rows)
	if role == "guest":
		_build_guest()
	else:
		_build_host()
	rows.decks.chosen.connect(func(_i: int) -> void:
		_show_decks()
		if role == "guest" and state.role != "":
			show_state(state))   # Ready up follows the guest's choice at once
	button.disabled = true
	_show_decks()
	fit_content()


func _build_guest() -> void:
	host_seat = GiltSeat.new("Host", "Connecting…", null, "loader", true)
	host_seat.name = "HostSeat"
	seat = GiltSeat.yours("Guest")
	_add_seats()
	button = add_start("Ready up", func(): ready_toggled.emit(not state.guest_ready))
	button.name = "ReadyUp"
	rows.lock_best_of(0, false)
	rows.lock_decks(true)


func _build_host() -> void:
	host_seat = GiltSeat.yours("Host")
	seat = GiltSeat.new("Open Seat", "Invite a friend", null, "user-plus", true)
	seat.name = "OpenSeat"
	seat.clickable = true
	seat.pressed.connect(invite_pressed.emit)
	_add_seats()
	body.add_child(_lan_switch())
	button = add_start(START_TEXT if resume.is_empty() else RESUME_TEXT, start_pressed.emit)
	if not resume.is_empty():
		rows.lock_best_of(int(resume.get("best_of", 3)), true)
		rows.show_decks(_mode(resume.get("deck_modes", []), 0))
		rows.lock_decks(true)
		seat.set_player(_resume_opponent(), RESUME_INVITE, null, "user-plus", true)
		_show_score(resume.get("scores", []))


func _add_seats() -> void:
	var seats := GiltSeat.pair(host_seat, seat)
	_versus = seats.get_node("Versus") as Label
	body.add_child(seats)


## Whether the game is also open on the local network (remembered, SessionOptions.host_lan).
func _lan_switch() -> Control:
	var row := HBoxContainer.new()
	row.name = "LanRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var check := GiltCheck.new("LAN", _options.host_lan)
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SettingsForm.toggle_sound(check)
	check.toggled.connect(func(on: bool) -> void:
		_options.set_host_lan(on)
		lan_toggled.emit(on))
	check.name = "Lan"
	row.add_child(check)
	var icon := Gilt.icon_rect("lan", 18.0, Gilt.GOLD)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	return row


## Shows lobby state `s` (NetSession.lobby_state()).
func show_state(s: LobbyState) -> void:
	state = s
	if role == "guest":
		_show_guest()
	else:
		_show_host()


## Guest: the host's seat and settings (live), the ready tick on the player's seat, Ready up / Unready.
func _show_guest() -> void:
	var known := state.connected
	host_seat.set_player(state.host_name if state.host_name != "" else "Host",
		"Host  ·  %s" % PlayerProfile.RANK_SHORT if known else "Connecting…",
		PlayerProfile.seat_avatar(state.host_icon, state.host_avatar), "user" if known else "loader", not known)
	if state.spectator:
		# A saved series' seat names its saved opponent while they are away.
		var named := state.guest_joined or (state.resume and state.guest_name != "")
		seat.set_player(state.guest_name if named else "Open Seat", "", null, "user", not state.guest_joined)
	seat.ready_mark = known and state.guest_ready
	rows.lock_best_of(state.best_of, known)
	# A saved series' lobby: the guest's deck is the save's.
	var resuming := state.resume and known
	if resuming:
		rows.show_decks(_mode(state.deck_modes, 1))
	_show_score(state.scores if resuming else [])
	if resuming and state.spectator:
		notice.emit(RESUME_SPECTATOR_TEXT % state.guest_name)
	# The deck mode is the guest's own choice until they ready up.
	rows.lock_decks(resuming or not known or state.guest_ready or state.spectator)
	_show_decks()
	button.text = "Unready" if state.guest_ready else "Ready up"
	button.disabled = not known or state.spectator \
		or not (resuming or state.guest_ready or SeriesRows.has_deck_mode(_options))


## Host: the right seat (open, the saved opponent's or the guest's) and whether the series can start. The open seat invites
## only over Steam; with neither Steam nor the local network it is faded.
func _show_host() -> void:
	# The lobby keeps the host's choice when this panel is built again (a start that failed).
	var held := _mode(state.deck_modes, 0)
	if held in Series.DECK_MODES and not SeriesRows.has_deck_mode(_options):
		_options.series["deck_mode"] = held
		rows.show_decks(held)
	if state.guest_joined:
		seat.set_player(state.guest_name if state.guest_name != "" else "Guest", "Guest  ·  %s" % PlayerProfile.RANK_SHORT,
			PlayerProfile.seat_avatar(state.guest_icon, state.guest_avatar), "user")
	elif not resume.is_empty():
		seat.set_player(_resume_opponent(), RESUME_INVITE if state.steam else "", null, "user-plus", true)
	else:
		seat.set_player("Open Seat", "Invite a friend" if state.steam else "", null, "user-plus", true)
	seat.clickable = state.steam and not state.guest_joined
	seat.ready_mark = state.guest_joined and state.guest_ready
	var is_open := state.steam or state.lan
	seat.modulate.a = 1.0 if is_open else CLOSED_ALPHA
	_show_decks()
	button.disabled = not (is_open and state.can_start)


## The seats' deck pictures (each player's own deck or draft) from the lobby state; this player's seat follows the local
## choice until the state echoes it. An empty seat shows none.
func _show_decks() -> void:
	var mine := String(_options.series.get("deck_mode", ""))
	if role == "guest":
		if state.spectator or state.resume:
			mine = _mode(state.deck_modes, 1)
		host_seat.deck_art = deck_art(_mode(state.deck_modes, 0)) if state.connected else ""
		seat.deck_art = deck_art(mine) if (state.guest_joined or not state.spectator) else ""
	elif not resume.is_empty():
		# The saved series' decks, the absent opponent's too.
		host_seat.deck_art = deck_art(_mode(resume.get("deck_modes", []), 0))
		seat.deck_art = deck_art(_mode(resume.get("deck_modes", []), 1))
	else:
		host_seat.deck_art = deck_art(mine)
		seat.deck_art = deck_art(_mode(state.deck_modes, 1)) if state.guest_joined else ""


## The seat picture of deck mode `mode` ("pending": a seated player who has not chosen yet).
static func deck_art(mode: String) -> String:
	match mode:
		"starter": return "stack"
		"draft": return "draft"
	return "pending"


## Seat `i`'s deck mode in a [host, guest] pair ("" when the pair is not there).
static func _mode(modes: Array, i: int) -> String:
	return str(modes[i]) if modes.size() == 2 else ""


## The saved opponent of the resumed series, as seats show names.
func _resume_opponent() -> String:
	var names: Array = resume.get("names", [])
	return SteamBridge.display_name(String(names[1])) if names.size() > 1 else "Open Seat"


## Between the seats: `scores` ([host, guest]) as "1 — 0", or "VS" when empty.
func _show_score(scores: Array) -> void:
	if scores.size() == 2:
		_versus.text = "%d — %d" % [int(scores[0]), int(scores[1])]
		_versus.add_theme_font_size_override("font_size", SCORE_PX)
		_versus.add_theme_color_override("font_color", Gilt.GOLD_L)
	else:
		_versus.text = "VS"
		_versus.remove_theme_font_size_override("font_size")
		_versus.remove_theme_color_override("font_color")
