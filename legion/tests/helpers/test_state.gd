class_name TestState
extends RefCounted
## The static state suites change and do not always give back (a save folder, the motion flags, play speed). A suite that
## leaves one set makes the next suite in its shard start from it, and the order of suites in a shard moves whenever run
## times change. UiSuite resets these around each suite; any other suite may call reset() in before() and after().


## Puts what suites change back to where an automated run starts.
static func reset() -> void:
	SeriesStore.DIR = SeriesStore.TEST_DIR
	UIStyle.reduce_motion = false
	UIStyle.fast_anim = false
	Engine.time_scale = 1.0
