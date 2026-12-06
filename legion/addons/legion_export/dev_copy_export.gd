@tool
extends EditorExportPlugin
## After every Windows export (editor or `--export-release`), copies the whole export folder to its dev
## sibling with the executable and pack renamed for dev. Owner, 4 Dec 2026: builds live in
## build/<platform>-<channel>/Legion-<channel>.exe, so build/windows-playtest/Legion-playtest.exe is copied to
## build/windows-dev/Legion-dev.exe (a "-playtest" suffix on the folder and name is replaced by "-dev"; without
## one, "-dev" is appended). The game labels telemetry from an executable whose name ends in "-dev" as `dev`
## (TelemetryConfig), so the playtest exe records `playtest` and the dev exe `dev`. Both always come from the
## same export, so they can never drift apart.

const DEV_SUFFIX := "-dev"
const PLAYTEST_SUFFIX := "-playtest"

var _path := ""


func _get_name() -> String:
	return "LegionDevCopy"


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_path = path if "windows" in features and path.get_extension().to_lower() == "exe" else ""


func _export_end() -> void:
	if _path == "" or _path.get_file().get_basename().ends_with(DEV_SUFFIX):
		return
	var src_dir := ProjectSettings.globalize_path(_path).get_base_dir()
	var name := _path.get_file().get_basename()
	var dst_dir := dev_name_for(src_dir.rstrip("/\\"))
	var dev_name := dev_name_for(name)
	var err := copy_build(src_dir, dst_dir, name, dev_name)
	if err != OK:
		push_error("Legion export: could not write the dev copy in %s (%s)" % [dst_dir, error_string(err)])
	else:
		print("Legion export: dev copy written to %s/%s.exe" % [dst_dir, dev_name])
	_path = ""


## The dev counterpart of a playtest folder path or program name: "-playtest" becomes "-dev", otherwise
## "-dev" is appended. dev_name_for("C:/b/windows-playtest") == "C:/b/windows-dev";
## dev_name_for("Legion-playtest") == "Legion-dev"; dev_name_for("Legion") == "Legion-dev".
static func dev_name_for(playtest: String) -> String:
	if playtest.ends_with(PLAYTEST_SUFFIX):
		return playtest.substr(0, playtest.length() - PLAYTEST_SUFFIX.length()) + DEV_SUFFIX
	return playtest + DEV_SUFFIX


## Copies every file of `src_dir` into `dst_dir`, renaming "<name>.exe" / "<name>.pck" (and any
## other "<name>.*") to "<dev_name>.*" (default "<name>-dev"). Old dev files are replaced.
static func copy_build(src_dir: String, dst_dir: String, name: String, dev_name := "") -> Error:
	if dev_name == "":
		dev_name = name + DEV_SUFFIX
	var err := DirAccess.make_dir_recursive_absolute(dst_dir)
	if err != OK:
		return err
	var dir := DirAccess.open(src_dir)
	if dir == null:
		return DirAccess.get_open_error()
	for f in dir.get_files():
		var out := f
		if f.get_basename() == name:
			out = dev_name + "." + f.get_extension()
		err = DirAccess.copy_absolute(src_dir.path_join(f), dst_dir.path_join(out))
		if err != OK:
			return err
	return OK
