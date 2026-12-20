class_name FxPlan
extends RefCounted
## The schedule of one batch of events: what plays and when. FxBatchPlanner fills it, FxPlayer plays it.
##
## Steps are placed at a cursor `t` that the planner moves on. A batch that runs long is squeezed to fit MAX_TIME; a
## hold (a set piece, a spotlight) and a step's `inner` time are never squeezed, so an effect keeps its full length and
## a cue inside it stays on its moment.

## A batch is squeezed to fit this many seconds (holds are added afterwards).
const MAX_TIME := 3.0

## Where the next event starts (seconds into the batch, before holds and squeezing).
var t := 0.0
## When the attack now playing is over: the next attack waits for it.
var attack_end := 0.0
var steps: Array[Step] = []
var _held := 0.0


## One thing to play.
class Step extends RefCounted:
	var at: float
	var play: Callable
	## What it is, for tests and dev tools ("attack", "sfx:impact", "summon:0:2").
	var tag: String
	## Seconds into an effect that started `at`.
	var inner: float
	## Seconds of the holds that come before it.
	var held: float


## Adds a step at `at` (`inner` seconds into the effect that starts there).
func add(at: float, tag: String, play: Callable, inner: float = 0.0) -> void:
	var s := Step.new()
	s.at = at
	s.tag = tag
	s.play = play
	s.inner = inner
	s.held = _held
	steps.append(s)


## Everything added after this waits `seconds` longer.
func hold(seconds: float) -> void:
	_held += seconds


## When each step plays, in seconds from the start of the batch at `scale` real seconds per animation second.
func times(scale: float) -> Array[float]:
	var last := 0.0
	for s in steps:
		last = maxf(last, s.at)
	var squeeze := 1.0 if last <= MAX_TIME else MAX_TIME / last
	var out: Array[float] = []
	for s in steps:
		out.append((s.at * squeeze + s.held + s.inner) * scale)
	return out
