extends SceneTree
## Writes what the prompt pane shows and answers for every stored prompt view (prompt_recorder.gd), as readable JSON. Two
## versions of the code that write the same file show the same prompts.
##
##   godot --headless --path legion -s res://tests/tools/record_prompts.gd -- --views=<file> --out=<file>
##       [--size=1600x1000] [--resize=1280x720] [--motion]
##
## With --golden=<file> instead of --out it writes the short record that tests/integration/ui/prompt_pane_golden_test.gd
## keeps, for the test's two windows.

const Recorder := preload("res://tests/tools/prompt_recorder.gd")

var opts := {"views": "", "out": "", "size": "1600x1000", "resize": "", "motion": "", "golden": ""}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() == 2 else "on"
	_run.call_deferred()


func _size(text: String) -> Vector2:
	return Vector2.ZERO if text == "" else Vector2(float(text.get_slice("x", 0)), float(text.get_slice("x", 1)))


func _run() -> void:
	SeriesStore.DIR = "user://test_saves_prompts"
	PlayerProgress.persist = false
	CardDB.ensure_loaded()
	if opts["golden"] != "":
		var kept := {}
		for window in ["1600x1000", "1280x720"]:
			kept[window] = await Recorder.golden(root, opts["views"], window)
		_write(opts["golden"], kept)
		quit(0)
		return
	var rec := Recorder.new(root)
	var out := []
	for e in Recorder.load_views(opts["views"]):
		await rec.open_screen(_size(opts["size"]))
		UIStyle.reduce_motion = opts["motion"] == ""
		out.append(await rec.record(e, _size(opts["resize"])))
		await rec.close_screen()
	_write(opts["out"], out)
	quit(0)


func _write(path: String, what: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(what, " ", false))
	f.close()
	print("RECORDED %d" % what.size())
