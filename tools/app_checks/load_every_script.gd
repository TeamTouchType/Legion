extends Node
## Runs inside an exported app (tools/export_all.py check_app_scripts adds it as an autoload) and loads every script the
## app holds. The exported game accepts less than the editor: Object.free() called without a receiver compiles there and
## not here, so only this finds a build that can not start. Prints "LOAD FAILED <path>" for each script that does not
## load, then "DONE <loaded> of <found> scripts", and quits.


func _ready() -> void:
	var paths: Array[String] = []
	_collect("res://src", paths)
	var loaded := 0
	for path in paths:
		var script := load(path) as GDScript
		if script != null and (script.can_instantiate() or script.is_abstract()):
			loaded += 1
		else:
			print("LOAD FAILED ", path)
	print("DONE %d of %d scripts" % [loaded, paths.size()])
	get_tree().quit()


func _collect(folder: String, out: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(sub), out)
	for file in DirAccess.get_files_at(folder):
		var path := folder.path_join(file.trim_suffix(".remap"))   # an exported script lists as "<name>.gd.remap"
		if path.ends_with(".gd") and not path in out:
			out.append(path)
