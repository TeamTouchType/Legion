@tool
extends EditorExportPlugin
## After every Windows export (editor or `--export-release`), copies the whole export folder to its dev
## sibling with the executable and pack renamed for dev. Owner, 4-6 Dec 2026: builds live in
## build/<platform>-<channel>/Legion-<channel>-<version>.exe, so build/windows-playtest/Legion-playtest-0.8.7.exe
## is copied to build/windows-dev/Legion-dev-0.8.7.exe (a "-playtest" suffix on the folder and name is replaced
## by "-dev", keeping the name's "-<version>" (application/config/version); without one, "-dev" is inserted
## before the version). The game labels telemetry from an executable named "<name>-dev" or
## "<name>-dev-<version>" as `dev` (TelemetryConfig), so the playtest exe records `playtest` and the dev exe
## `dev`. Both always come from the same export, so they can never drift apart. Older programs left in the
## export folder (another version, or the unversioned name) are not copied; tools/export_all.py removes them
## after a checked export.

const DEV_SUFFIX := "-dev"
const PLAYTEST_SUFFIX := "-playtest"
const VERSION_SETTING := "application/config/version"

var _path := ""


func _get_name() -> String:
	return "LegionDevCopy"


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_path = path if "windows" in features and path.get_extension().to_lower() == "exe" else ""


func _export_end() -> void:
	var version := String(ProjectSettings.get_setting(VERSION_SETTING, ""))
	if _path == "" or _path.get_file().get_basename().trim_suffix("-" + version).ends_with(DEV_SUFFIX):
		_path = ""
		return
	var src_dir := ProjectSettings.globalize_path(_path).get_base_dir()
	var name := _path.get_file().get_basename()
	var dst_dir := dev_name_for(src_dir.rstrip("/\\"))
	var dev_name := dev_name_for(name, version)
	var err := copy_build(src_dir, dst_dir, name, dev_name, version)
	if err != OK:
		push_error("Legion export: could not write the dev copy in %s (%s)" % [dst_dir, error_string(err)])
	else:
		print("Legion export: dev copy written to %s/%s.exe" % [dst_dir, dev_name])
	_path = ""


## The dev counterpart of a playtest folder path or program name: "-playtest" becomes "-dev", otherwise
## "-dev" is appended; a trailing "-<version>" stays at the end. dev_name_for("C:/b/windows-playtest") ==
## "C:/b/windows-dev"; dev_name_for("Legion-playtest") == "Legion-dev"; dev_name_for("Legion") == "Legion-dev";
## dev_name_for("Legion-playtest-0.8.7", "0.8.7") == "Legion-dev-0.8.7".
static func dev_name_for(playtest: String, version := "") -> String:
	var tail := ""
	if version != "" and playtest.ends_with("-" + version):
		tail = "-" + version
		playtest = playtest.substr(0, playtest.length() - tail.length())
	if playtest.ends_with(PLAYTEST_SUFFIX):
		return playtest.substr(0, playtest.length() - PLAYTEST_SUFFIX.length()) + DEV_SUFFIX + tail
	return playtest + DEV_SUFFIX + tail


## True when the file `f` is another build of the program `name` (its exe, pck, ...): the same program
## without a version or with a different "-<version>". is_other_program("Legion-playtest.exe",
## "Legion-playtest-0.8.7", "0.8.7") and is_other_program("Legion-playtest-0.8.6.pck", ...) are true;
## "Legion-playtest-0.8.7.exe" and "steam_api64.dll" are not.
static func is_other_program(f: String, name: String, version := "") -> bool:
	var base := f.get_basename()
	if base == name:
		return false
	var program := name
	if version != "" and name.ends_with("-" + version):
		program = name.substr(0, name.length() - version.length() - 1)
	if base == program:
		return true
	if not base.begins_with(program + "-"):
		return false
	return RegEx.create_from_string("^\\d+(\\.\\d+)*$").search(base.substr(program.length() + 1)) != null


## Copies every file of `src_dir` into `dst_dir`, renaming "<name>.exe" / "<name>.pck" (and any
## other "<name>.*") to "<dev_name>.*" (default "<name>-dev"). Other versions of the program in
## `src_dir` (is_other_program) are skipped. Old dev files of the same name are replaced.
static func copy_build(src_dir: String, dst_dir: String, name: String, dev_name := "", version := "") -> Error:
	if dev_name == "":
		dev_name = name + DEV_SUFFIX
	var err := DirAccess.make_dir_recursive_absolute(dst_dir)
	if err != OK:
		return err
	var dir := DirAccess.open(src_dir)
	if dir == null:
		return DirAccess.get_open_error()
	for f in dir.get_files():
		if is_other_program(f, name, version):
			continue
		var out := f
		if f.get_basename() == name:
			out = dev_name + "." + f.get_extension()
		err = DirAccess.copy_absolute(src_dir.path_join(f), dst_dir.path_join(out))
		if err != OK:
			return err
	return OK
