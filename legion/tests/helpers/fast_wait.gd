extends RefCounted
## Waits for motion to settle without taking its full time: the game runs SPEED times faster during the wait, so the
## same game seconds pass and every tween and timer still runs. Only for waits where longer does no harm (something has
## come to rest); a check of what is still in flight waits at play speed.

const SPEED := 4.0


## Lets `secs` game seconds pass, then puts play speed back.
static func settle(secs: float) -> void:
	Engine.time_scale = SPEED
	await (Engine.get_main_loop() as SceneTree).create_timer(secs).timeout
	Engine.time_scale = 1.0
