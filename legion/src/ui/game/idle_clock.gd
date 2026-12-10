class_name IdleClock
extends RefCounted
## Owner (10 Dec 2026): "a ticking clock ... it should play when the user hasn't clicked for 15s, and should play
## every 15s after that if no buttons are still pressed". While it is this screen's player's move (their turn
## with nothing pending, or a choice of theirs pending), time without a mouse click or key press is counted;
## at IDLE_S seconds the `clock_tick` cue plays, and again every IDLE_S seconds while still idle. Any click or
## key press, and any stretch where the player is not the one to act, starts the count again.
## Not in the tutorial (lessons are read at the player's own pace), for spectators, while the game is paused,
## ending or won. Presentation only: the rules engine never sees it.

## Seconds without a click before the first tick, and between later ticks.
const IDLE_S := 15.0
const SOUND := "clock_tick"

## Seconds idle while it was the player's move.
var idle := 0.0
## Ticks played in the current idle stretch.
var ticks := 0
## Plays a cue (tests inject a recorder).
var play: Callable = func(name: String) -> void: Sfx.play(name, 0.0, 0.0)


## A click or key press: the player is active, the count starts again.
func poke(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)
	if pressed:
		reset()


## Starts the idle count again.
func reset() -> void:
	idle = 0.0
	ticks = 0


## Advances the count by `dt` seconds; `awaiting` says whether it is the player's move right now.
func advance(awaiting: bool, dt: float) -> void:
	if not awaiting:
		reset()
		return
	idle += dt
	if idle >= IDLE_S * float(ticks + 1):
		ticks += 1
		play.call(SOUND)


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
	if bool((view.get("net", {}) as Dictionary).get("paused", false)):
		return false
	var pd: Dictionary = mv.get("pending", {})
	if not pd.is_empty():
		return bool(pd.get("mine", false))
	return int(mv.get("active", -1)) == gs.me() and not bool(mv.get("resolving", false))
