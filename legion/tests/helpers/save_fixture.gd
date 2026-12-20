extends RefCounted
## The files an earlier release saved (tests/fixtures/saves/<version>, written by tests/tools/write_save_fixtures.gd on a
## copy of that release), and comparing them with what today's code makes of them.
## Use with `const SaveFixture := preload("res://tests/helpers/save_fixture.gd")`.

const ROOT := "res://tests/fixtures/saves/"


## Copies fixture `name` of `version` to `to` (a user:// path), over any file there.
static func install(version: String, name: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var f := FileAccess.open(to, FileAccess.WRITE)
	f.store_string(text(version, name))
	f.close()


static func text(version: String, name: String) -> String:
	return FileAccess.get_file_as_string(ROOT + version + "/" + name)


## Fixture `name`, parsed afresh: a caller may change it.
static func json(version: String, name: String) -> Variant:
	return JSON.parse_string(text(version, name))


static func json_file(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## A settings file as {section: {key: value}}.
static func cfg(path: String) -> Dictionary:
	var out := {}
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return out
	for s in cf.get_sections():
		out[s] = {}
		for k in cf.get_section_keys(s):
			out[s][k] = cf.get_value(s, k)
	return out


## Every place `now` differs from `saved`: keys gone, keys added, values changed, as readable lines ([] when alike).
## Whole numbers compare by value (JSON has only floats). `skip` names keys left out, at any depth.
static func diff(saved: Variant, now: Variant, skip: Array = [], at: String = "") -> Array:
	if saved is Dictionary and now is Dictionary:
		var out := []
		for k in saved:
			if str(k) in skip:
				continue
			if not now.has(k):
				out.append("%s.%s is gone" % [at, k])
			else:
				out.append_array(diff(saved[k], now[k], skip, "%s.%s" % [at, k]))
		for k in now:
			if not saved.has(k) and not (str(k) in skip):
				out.append("%s.%s is new" % [at, k])
		return out
	if saved is Array and now is Array:
		if saved.size() != now.size():
			return ["%s has %d entries, was %d" % [at, now.size(), saved.size()]]
		var out := []
		for i in saved.size():
			out.append_array(diff(saved[i], now[i], skip, "%s[%d]" % [at, i]))
		return out
	var numbers: bool = (saved is int or saved is float) and (now is int or now is float)
	if numbers and is_equal_approx(float(saved), float(now)):
		return []
	if not numbers and typeof(saved) == typeof(now) and saved == now:
		return []
	return ["%s is %s, was %s" % [at, now, saved]]


## `v` as it comes back from a JSON file.
static func through_json(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


## False on a computer's real home folder: a test that has to write a player's real path must not run there
## (tools/run_tests_parallel.py gives every shard a home of its own).
static func private_home() -> bool:
	return OS.get_environment("HOME").get_file() != OS.get_environment("USER")
