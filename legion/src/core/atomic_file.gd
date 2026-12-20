class_name AtomicFile
extends RefCounted
## Writes the player's files so that a crash cannot lose them, and reads them back. Every store goes through it.
##
## A write goes to "<path>.tmp", is checked to be whole, and only then takes the place of the old file. Whenever the
## process stops, either the old or the new content is on disk and the next read finds it:
##   - macOS and Linux replace a file in one step, so <path> always exists;
##   - on Windows Godot deletes the old file and then moves the new one. Between the two only the whole .tmp exists:
##     recover() moves it into place.
## Releases up to 0.8.26 could also leave a ".bak" (the old version, set aside while the new one was moved in);
## recover() restores that too.
## Godot has no call that forces data onto the disk, so a power cut just after a write is outside this promise.
##
##     if AtomicFile.write_json(PATH, data) != OK:
##         push_warning("not saved")
##     var data: Variant = AtomicFile.read_json(PATH)                         # null: none, or unreadable
##     AtomicFile.update_config(CFG, "audio", {"volume": 0.5, "muted": false})   # the other sections stay
##
## Not thread-safe: two threads must not write the same path at once.

const TEMP := ".tmp"
const BACKUP := ".bak"
## Where set_aside keeps a file that can not be read.
const BROKEN := ".corrupt"
## Wait before the one retry when another program (a virus scanner, a sync client) holds the file.
const RETRY_MS := 20


# ---------------------------------------------------------------- writing

## Replaces the file at `path` with `text`; its folder must exist. On an error the old content stays.
static func write_text(path: String, text: String) -> Error:
	recover(path)   # the .tmp about to be overwritten could be the only copy
	var err := _write_temp(path, text)
	return err if err != OK else _replace(path)


## write_text of `data` as JSON.
static func write_json(path: String, data: Variant, indent: String = "") -> Error:
	return write_text(path, JSON.stringify(data, indent))


## Sets `values` ({key: value}) in `section` of the ConfigFile at `path`, in one write; everything else in it stays. What
## can be read of a damaged file is kept, and the damaged file set aside; a file that can not be opened is left alone.
static func update_config(path: String, section: String, values: Dictionary) -> Error:
	var cf := ConfigFile.new()
	if exists(path):
		var f := _open(path)
		if f == null:
			return FileAccess.get_open_error()
		if cf.parse(f.get_as_text()) != OK:
			set_aside(path)
	for key in values:
		cf.set_value(section, String(key), values[key])
	return write_text(path, cf.encode_to_text())


static func _write_temp(path: String, text: String) -> Error:
	var bytes := text.to_utf8_buffer()
	var f := FileAccess.open(path + TEMP, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	f.flush()
	f.close()
	# Flushing reports no error on a full disk: the size tells.
	f = FileAccess.open(path + TEMP, FileAccess.READ)
	if f != null and f.get_length() == bytes.size():
		return OK
	f = null
	_drop(path + TEMP)
	return ERR_FILE_CANT_WRITE


static func _replace(path: String) -> Error:
	if FileAccess.file_exists(path):
		_drop(path + BACKUP)   # an old release's leftover: recover() would take it for the newest version
	var err := DirAccess.rename_absolute(path + TEMP, path)
	if err != OK:
		OS.delay_msec(RETRY_MS)
		err = DirAccess.rename_absolute(path + TEMP, path)
	if err != OK and FileAccess.file_exists(path):
		_drop(path + TEMP)
	return err


# ---------------------------------------------------------------- reading

## Finishes or undoes a write that was cut short: when `path` is missing, its .bak or .tmp takes its place.
static func recover(path: String) -> void:
	if FileAccess.file_exists(path):
		return
	if FileAccess.file_exists(path + BACKUP):
		if DirAccess.rename_absolute(path + BACKUP, path) == OK:
			_drop(path + TEMP)
	elif FileAccess.file_exists(path + TEMP):
		DirAccess.rename_absolute(path + TEMP, path)


## True when there is a file at `path` (recovered if need be).
static func exists(path: String) -> bool:
	recover(path)
	return FileAccess.file_exists(path)


## The text of the file at `path`, "" when there is none or it can not be opened.
static func read_text(path: String) -> String:
	if not exists(path):
		return ""
	var f := _open(path)
	return f.get_as_text() if f != null else ""


## The JSON value in the file at `path`; null when there is none or it does not parse.
static func read_json(path: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(read_text(path)) == OK else null


## The ConfigFile at `path`: empty when there is none, the part before the damage when it is cut short.
static func read_config(path: String) -> ConfigFile:
	var cf := ConfigFile.new()
	cf.parse(read_text(path))
	return cf


## The names of the files in folder `dir` that end with `suffix`, those of interrupted writes recovered first.
static func files(dir: String, suffix: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for fn in DirAccess.get_files_at(dir):
		for left in [BACKUP, TEMP]:
			if fn.ends_with(suffix + left):
				recover(dir.path_join(fn.trim_suffix(left)))
	for fn in DirAccess.get_files_at(dir):
		if fn.ends_with(suffix):
			out.append(fn)
	return out


static func _open(path: String) -> FileAccess:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		OS.delay_msec(RETRY_MS)
		f = FileAccess.open(path, FileAccess.READ)
	return f


# ---------------------------------------------------------------- removing

## Deletes the file at `path` and whatever an interrupted write left beside it, so it can not come back.
static func remove(path: String) -> void:
	for p in [path + TEMP, path + BACKUP, path]:
		_drop(p)


## Copies an unreadable file to "<path>.corrupt", before the next write replaces it.
static func set_aside(path: String) -> void:
	DirAccess.copy_absolute(path, path + BROKEN)


static func _drop(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
