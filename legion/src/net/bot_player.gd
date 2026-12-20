class_name BotPlayer
extends Node
## Drives one LocalHost seat with a BotBrain. It reacts to that seat's view changes, waits a
## human-readable delay (and for the board animations to finish) before every move, thinks on a
## worker thread so the screen never stutters, then submits the move like a player would.

## Emitted after each command the bot sends (dev checks and tests).
signal moved(cmd: Dictionary)

## Pause before a move (seconds); attacks and phase changes get a little longer.
const THINK_DELAY := 0.9
const ATTACK_DELAY := 1.3
const PHASE_DELAY := 0.8
const CHOICE_DELAY := 0.8
const STAGE_DELAY := 1.2
## Pause before the bot presses Start next duel: short, so the player never waits on it.
const START_DELAY := 0.4
## Longest wait (s) for the game's opening (the coin flip and the deal) before a move: a safety net, the coin takes ~8 s.
const OPENING_WAIT_MAX := 15.0
## Safety valve: a turn never takes more bot moves than this.
const MAX_MOVES_PER_TURN := 40
## The difficulty of every campaign enemy (a BotWeights.LEVELS name).
const CAMPAIGN_LEVEL := "hard"

## Host the bot plays on.
var host: LocalHost
## Seat the bot plays.
var seat: int = 1
## Decision maker.
var brain: BotBrain
## Factor of every pause, asked each time (1 when not set): the launcher shortens them when animations are fast.
var pace: Callable
## Whether the board is still showing the last move (never when not set): the bot waits for it before its next one.
var busy: Callable
## Whether the player is still watching the game open (never when not set): the coin flip's result and the deal come
## first (owner, 20 Dec 2026).
var opening: Callable

var _running := false
var _turn_key := ""
var _moves_this_turn := 0
var _last_err := ""
## Consecutive refused commands; after a few the bot waits for the next view instead of retrying.
var _refusals := 0
## The worker thread while the brain is thinking, else null.
var _thread: Thread
## The seat's view changed while _step was running.
var _changed := false


## Starts the bot on host `h` at `bot_seat`. `pace_of`, `is_busy` and `is_opening` tie it to what the player sees (pace,
## busy, opening).
func start(h: LocalHost, bot_seat: int, pace_of: Callable = Callable(), is_busy: Callable = Callable(),
		is_opening: Callable = Callable()) -> void:
	host = h
	seat = bot_seat
	pace = pace_of
	busy = is_busy
	opening = is_opening
	brain = BotBrain.new(seat, -1, BotWeights.for_level(level_for(host.series)))
	# Tables filled on first use: filled here, before the worker thread and the screens both read them.
	EffectEngine.fill_shared_tables()
	CardOffers.choose_pool()
	BotLessons.ensure_loaded()
	host.seats[seat].view_changed.connect(func(_v): _poke())
	host.error.connect(func(s, t): if s == seat: _last_err = t)
	_poke()


## The difficulty the bot plays series `s` at: CAMPAIGN_LEVEL in a campaign room, else the series' own (Series.bot_level),
## BotWeights.DEFAULT_LEVEL when it has none or an unknown one.
static func level_for(s: Series) -> String:
	if s.is_campaign():
		return CAMPAIGN_LEVEL
	var level := s.bot_level()
	return level if level in BotWeights.LEVELS else BotWeights.DEFAULT_LEVEL


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null


func _poke() -> void:
	if _running:
		_changed = true
		return
	if not is_inside_tree():
		return
	_running = true
	_step.call_deferred()


func _step() -> void:
	while is_inside_tree():
		_changed = false
		var s := host.series
		var cmd := {}
		var delay := STAGE_DELAY
		if s.stage == Series.STAGE_GAME:
			var m := s.game
			if m.winner != -1 or (m.pending.is_empty() and m.active != seat) or (not m.pending.is_empty() and int(m.pending["player"]) != seat):
				break
			var key := "%d:%d" % [s.game_no, m.turn]
			if key != _turn_key:
				_turn_key = key
				_moves_this_turn = 0
			await _wait_for_opening()
			await _wait(0.35)
			await _wait_for_animations()
			# What it remembers of the opponent's deck from earlier games of the series.
			brain.memory = s.seen_cards[seat].duplicate()
			# Campaign enemies prioritise their deck's main card.
			brain.star_card = int(s.campaign.get("enemy_main", -1)) if s.is_campaign() and seat == 1 else -1
			var t0 := Time.get_ticks_msec()
			cmd = await _think(brain.decide.bind(m.clone_for_sim()))
			if cmd.is_empty():
				if _changed:
					continue
				break
			if _moves_this_turn >= MAX_MOVES_PER_TURN and m.pending.is_empty():
				cmd = {"t": "next_phase"}
			# The time spent thinking counts towards the human-readable pause before the move.
			var thought := float(Time.get_ticks_msec() - t0) / 1000.0
			delay = maxf(0.0, _delay_for(cmd, m) - thought / _pace())
		else:
			cmd = await _think(brain.series_command.bind(BotDrafter.snapshot(s)))
			if cmd.is_empty():
				if _changed:
					continue             # the player acted meanwhile (locked a deck in): there may be something to do now
				break
			if String(cmd.get("t", "")) == "start_duel":
				delay = START_DELAY
		await _wait(delay)
		if not is_inside_tree() or host.series != s:
			break
		_last_err = ""
		host.handle(seat, cmd)
		moved.emit(cmd)
		_moves_this_turn += 1
		if _last_err != "":
			_refusals += 1
			if _refusals >= 3:
				break
			_recover()
		else:
			_refusals = 0
	_running = false


## A refused command (should not happen): answer or leave the choice simply, else move on.
func _recover() -> void:
	var m := host.series.game if host.series.stage == Series.STAGE_GAME else null
	if m == null:
		return
	if not m.pending.is_empty() and int(m.pending["player"]) == seat:
		if m.pending["options"].is_empty() and not m.pending["cancellable"]:
			return
		host.handle(seat, BotBrain.simple_answers(m.pending)[0])
	elif m.pending.is_empty() and m.active == seat:
		host.handle(seat, {"t": "next_phase"})


func _delay_for(cmd: Dictionary, m: MatchEngine) -> float:
	match String(cmd.get("t", "")):
		"attack": return ATTACK_DELAY
		"next_phase": return PHASE_DELAY
		"choose", "cancel": return CHOICE_DELAY if m.pending.get("kind", "") != "trap_response" else ATTACK_DELAY
	return THINK_DELAY


## Runs `decision` (the brain on its own copy of the match or series, made on the main thread, so the live one can change
## meanwhile) on a worker thread. {} when the bot left the tree before it was done.
func _think(decision: Callable) -> Dictionary:
	_thread = Thread.new()
	_thread.start(decision)
	while _thread != null and _thread.is_alive():
		await get_tree().process_frame
	if _thread == null:
		return {}                    # _exit_tree waited for it
	var out: Dictionary = _thread.wait_to_finish()
	_thread = null
	return out


func _pace() -> float:
	return float(pace.call()) if pace.is_valid() else 1.0


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs * _pace()).timeout


## Waits until the player has seen the game open (`opening`), at most OPENING_WAIT_MAX seconds.
func _wait_for_opening() -> void:
	var until := Time.get_ticks_msec() + int(OPENING_WAIT_MAX * 1000.0)
	while opening.is_valid() and opening.call() and Time.get_ticks_msec() < until and is_inside_tree():
		await get_tree().create_timer(0.1).timeout


## Waits until the board animations the next move must follow are done (`busy`).
func _wait_for_animations() -> void:
	var t := 0
	while busy.is_valid() and busy.call() and t < 40:
		await get_tree().create_timer(0.1).timeout
		t += 1
