class_name IdleClock
extends RefCounted
## Owner (10 Dec 2026): a ticking clock while the player keeps the game waiting. Owner, 11 Dec 2026 (#13): "The timer
## sound effect should only play after 30s of inactivity (not clicking a button) the first time or if they haven't
## moved their mouse in 15s, and then every 15s after that if the inactivity continues".
##
## While it is this screen's player's move (their turn with nothing pending, or a choice of theirs pending) two
## counts run: seconds without a click (a mouse button or key press) and seconds without moving the mouse. The
## player is idle once either reaches its limit (CLICK_IDLE_S, MOVE_IDLE_S): the `clock_tick` cue plays at that
## moment and again every REPEAT_S seconds while they stay idle. A click starts both counts again; moving the
## mouse starts the mouse count again (still idle by the click count alone if that one has run out, so the ticks
## go on until a click). Any stretch where the player is not the one to act clears everything.
## Not in the tutorial (lessons are read at the player's own pace), for spectators, while the game is paused,
## ending or won. Presentation only: the rules engine never sees it.

## Seconds without a click (mouse button or key press) before the first tick.
const CLICK_IDLE_S := 30.0
## Seconds without moving the mouse before the first tick.
const MOVE_IDLE_S := 15.0
## Seconds between later ticks while the player stays idle.
const REPEAT_S := 15.0
## Smallest pointer move (px) that counts as moving the mouse (a jittery pointer does not keep the player active).
const MOVE_MIN_PX := 1.0
const SOUND := "clock_tick"

## Seconds since the last click while it was the player's move.
var since_click := 0.0
## Seconds since the mouse last moved while it was the player's move.
var since_move := 0.0
## Ticks played in the current idle stretch.
var ticks := 0
## Seconds into the current idle stretch since its last tick (valid while `ticks` > 0).
var since_tick := 0.0
## Plays a cue (tests inject a recorder).
var play: Callable = func(name: String) -> void: Sfx.play(name, 0.0, 0.0)


## Input from the player: a click or key press starts both counts again, a mouse move the mouse count.
func poke(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)
	if pressed:
		reset()
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() >= MOVE_MIN_PX:
		moved()


## Starts every count again (a click, or the player is not the one to act).
func reset() -> void:
	since_click = 0.0
	since_move = 0.0
	_end_stretch()


## The mouse moved: the mouse count starts again. The idle stretch ends unless the click count alone keeps it.
func moved() -> void:
	since_move = 0.0
	if since_click < CLICK_IDLE_S:
		_end_stretch()


## True while the player counts as idle (either count has run out).
func idle() -> bool:
	return since_click >= CLICK_IDLE_S or since_move >= MOVE_IDLE_S


## Advances the counts by `dt` seconds; `awaiting` says whether it is the player's move right now.
func advance(is_awaiting: bool, dt: float) -> void:
	if not is_awaiting:
		reset()
		return
	since_click += dt
	since_move += dt
	if not idle():
		_end_stretch()
		return
	if ticks == 0:
		# The stretch starts the moment the first count ran out (a long `dt` may overshoot it).
		ticks = 1
		since_tick = maxf(since_click - CLICK_IDLE_S, since_move - MOVE_IDLE_S)
		play.call(SOUND)
	else:
		since_tick += dt
	while since_tick >= REPEAT_S:
		since_tick -= REPEAT_S
		ticks += 1
		play.call(SOUND)


func _end_stretch() -> void:
	ticks = 0
	since_tick = 0.0


## True when the player at `gs` (a GameScreen) is the one to act: a game in progress, not the tutorial,
## not spectating, not paused or ending, and either their choice is pending or it is their turn with
## nothing pending or resolving.
static func awaiting(gs) -> bool:
	var view: Dictionary = gs.view
	var mv: Dictionary = gs.mv
	if mv.is_empty() or String(view.get("stage", "")) != "game" or int(mv.get("winner", -1)) != -1:
		return false
	if String(view.get("mode", "")) == "tutorial" or view.has("tutorial") or gs.is_spectator() or gs.game_ending():
		return false
	# Owner, 11 Dec 2026: "remove the timer ticking sound effect in solo games, campaign and vs bot": online only.
	if not gs.is_network():
		return false
	if bool((view.get("net", {}) as Dictionary).get("paused", false)):
		return false
	var pd: Dictionary = mv.get("pending", {})
	if not pd.is_empty():
		return bool(pd.get("mine", false))
	return int(mv.get("active", -1)) == gs.me() and not bool(mv.get("resolving", false))
