extends SceneTree
## Loads every script of the project, so a script that no longer compiles is found before anything uses it. Compiles only:
## no function runs (static variables get their first value).
##
##   godot --headless --path legion -s res://tests/tools/load_all.gd [-- <folder> ...]      (default: res://src res://tests)
##
## Prints "LOAD FAILED <path>" for each script that does not load and ends with "DONE <loaded> of <found> scripts, <n>
## failed". Exit code 1 when one failed. No DONE line means the run itself died. tools/check_scripts.py runs this, reads
## the engine's own messages too, and counts warnings.

const FOLDERS: Array[String] = ["res://src", "res://tests"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths: Array[String] = []
	var folders: Array[String] = []
	folders.assign(OS.get_cmdline_user_args())
	for folder in (FOLDERS if folders.is_empty() else folders):
		_collect(folder, paths)
	var failed := 0
	for path in paths:
		print("LOADING ", path)
		if not _loads(path):
			failed += 1
			print("LOAD FAILED ", path)
	print("DONE %d of %d scripts, %d failed" % [paths.size() - failed, paths.size(), failed])
	quit(1 if failed > 0 or paths.is_empty() else 0)


func _collect(folder: String, out: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(sub), out)
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))


## True when the script at `path` compiles. A script with an error still comes back from load(), but it can not be
## instantiated; an @abstract class can not either, and is fine.
func _loads(path: String) -> bool:
	var script := load(path) as GDScript
	return script != null and (script.can_instantiate() or script.is_abstract())
