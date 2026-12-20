extends GdUnitTestSuite
## The setup every UI suite used to copy: a game screen or a plain host control in the tree, a local host, frames and
## polling. Not a test suite on its own (no tests, no before/after): a suite that needs it starts with
## `extends "res://tests/helpers/ui_suite.gd"` and keeps its own before_test and after_test. It resets the static state
## (TestState) before and after the suite: a suite with its own before() or after() starts it with `super()`.

const SCREEN_SIZE := Vector2(1600, 1000)


func before() -> void:
	TestState.reset()


func after() -> void:
	TestState.reset()


## A GameScreen of `size` in the tree, freed after the test (not attached to a seat yet).
func game_screen(size: Vector2 = SCREEN_SIZE) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = size
	add_child(gs)
	return gs


## An empty Control of `size` in the tree, freed after the test: the parent a widget is built in.
func host_control(size: Vector2 = SCREEN_SIZE) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = size
	add_child(host)
	return host


## A LocalHost in the tree that resumes series `s`, freed after the test.
func resume_host(s: Series) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	return host


## Lets `n` frames pass.
func settle(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame


## Polls `cond` (a Callable returning bool) once a frame for at most `max_frames` frames' worth of wall-clock time (60 a
## second); true as soon as it holds, else what it says at the end.
func wait_until(cond: Callable, max_frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + int(max_frames * 1000 / 60.0)
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()
