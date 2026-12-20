class_name LocalHost
extends Node
## Both seats of a series in one process: the player's seat and a BotPlayer's (series against the bot,
## the campaign) or a scripted opponent (the tutorial). Not a substitute for Steam multiplayer; it
## exercises the same authority and redacted views.

signal error(seat: int, text: String)

var series: Series
var seats: Array = []


func start(overrides: Dictionary) -> void:
	series = Series.new()
	if overrides.has("resume"):
		series = overrides["resume"]
	else:
		series.setup(overrides.duplicate())
	series.checkpoint.connect(func(): SeriesStore.save(series))
	Telemetry.attach_series(series, String(series.cfg.get("mode", "")), "local")
	StatsObserver.attach(series, String(series.cfg.get("mode", "")))
	for p in 2:
		var s := LocalSeat.new()
		s.seat = p
		s.host = self
		s.label = series.names[p]
		add_child(s)
		seats.append(s)
	broadcast()


func _exit_tree() -> void:
	StatsObserver.release(series)


func handle(p: int, cmd: Dictionary) -> void:
	if String(cmd.get("t", "")) == "suspend":
		# G01 Save and quit: the series is already saved at its checkpoint; refresh the save and
		# leave it resumable (nothing is forfeited). Refused during a duel, like a network host.
		if series.at_checkpoint() and series.stage != Series.STAGE_OVER:
			SeriesStore.save(series)
		else:
			error.emit(p, "A series can only be saved between duels.")
		return
	if String(cmd.get("t", "")) == "bot_deck":
		_bot_deck(p, cmd)
		return
	var err := series.submit(p, cmd)
	if err != "":
		error.emit(p, err)
		seats[p].status_changed.emit(err)
	broadcast()


## J24: the player (seat 0) of a bot series that lets them choose the bot's deck locks the bot's
## seat in with `cmd["deck"]` (a "pick_starter" or "custom_deck" command, checked by the Series like
## any other deck choice, so its telemetry source and Structure-deck name stay right). Local only:
## a network seat can never choose the other seat's deck.
func _bot_deck(p: int, cmd: Dictionary) -> void:
	var deck = cmd.get("deck", {})
	var err := ""
	if p != 0 or not series.bot_deck_pick():
		err = "Only the player of this bot series chooses the bot's deck."
	elif not (deck is Dictionary) or not (String(deck.get("t", "")) in ["pick_starter", "custom_deck"]):
		err = "Choose a deck for the bot."
	elif series.stage != Series.STAGE_DECKS:
		err = "Decks are already chosen."
	else:
		var d: Dictionary = (deck as Dictionary).duplicate()
		d.erase("looks")                 # card collection: the bot's cards show default cosmetics
		err = series.submit(1, d)
	if err != "":
		error.emit(p, err)
		seats[p].status_changed.emit(err)
	broadcast()


func broadcast() -> void:
	for p in 2:
		seats[p].deliver(series.view_for(p))


class LocalSeat:
	extends SeatClient
	var host: LocalHost

	func send(cmd: Dictionary) -> void:
		host.handle(seat, cmd)
