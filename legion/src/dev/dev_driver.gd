extends SceneTree
## Base of the dev drivers that open a window (`godot_bg.sh --path legion -s res://src/dev/<driver>.gd -- <out dir> ...`).
## It opens the window in the background (no focus taken, no vsync wait, 60 fps), can stop a stuck run after
## `watchdog_sec`, and gives the shared waiting helpers. A driver overrides `_configure` (read its arguments, set
## `out_dir`, `win`, `watchdog_sec`, `windowed`) and `_prepare` (stage its saves, start its run).
## Run only through tools/godot_bg.sh, never headless: these drivers draw.

## The window of a driver that sets none of its own.
const DEFAULT_SIZE := Vector2i(1600, 1000)

## Folder the run writes to (a user:// path when the caller gave none).
var out_dir := ""
## Window size in pixels, also the root viewport's.
var win := DEFAULT_SIZE
## Seconds before a run that did not finish is stopped; 0 for no limit.
var watchdog_sec := 0.0
## False for a mode that opens no window (an image diff).
var windowed := true


func _initialize() -> void:
	_configure(OS.get_cmdline_user_args())
	if windowed:
		open_window(win)
	if watchdog_sec > 0.0:
		create_timer(watchdog_sec).timeout.connect(func() -> void: quit())
	_prepare()


## Reads the driver's command-line arguments (after `--`). Sets `out_dir`, `win`, `watchdog_sec`, `windowed`.
func _configure(_args: PackedStringArray) -> void:
	pass


## Stages the run (save folders, scenes) and starts it; runs after the window is open.
func _prepare() -> void:
	pass


## The first argument that is not a `--flag`, or `fallback`.
static func first_plain_arg(args: PackedStringArray, fallback: String) -> String:
	for a in args:
		if not a.begins_with("--"):
			return a
	return fallback


## The value of the `--name=value` argument in `args`, or `fallback`.
static func flag_value(args: PackedStringArray, name: String, fallback: String = "") -> String:
	var prefix := "--%s=" % name
	for a in args:
		if a.begins_with(prefix):
			return a.split("=", true, 1)[1]
	return fallback


## "WxH" as a Vector2i (`fallback` when it is not that).
static func parse_size(text: String, fallback: Vector2i) -> Vector2i:
	var p := text.split("x")
	if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
		return Vector2i(int(p[0]), int(p[1]))
	return fallback


## Opens the window of `size` in the background: windowed, never takes the focus, no vsync wait (macOS pauses a
## covered window's vsync), 60 fps.
func open_window(size: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(size)
	root.size = size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60


## Waits `n` frames.
func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits `sec` seconds.
func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## Waits until `cond` is true or `secs` have passed; returns the last answer.
func _until(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()
