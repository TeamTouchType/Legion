extends RefCounted
## Reads the project's own source text, for tests that check names written in strings: a rename leaves them behind and the
## compiler says nothing. Comments are left out.
## Use with `const SourceScan := preload("res://tests/helpers/source_scan.gd")`.

static var _code: Dictionary = {}


## Every script under `folder` (res:// path), src/dev left out: [path].
static func scripts(folder: String = "res://src") -> Array:
	var out := []
	for sub in DirAccess.get_directories_at(folder):
		if folder.path_join(sub) != "res://src/dev":
			out.append_array(scripts(folder.path_join(sub)))
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".gd"):
			out.append(folder.path_join(f))
	return out


## The source of `path` without comments, line for line.
static func code(path: String) -> String:
	if not _code.has(path):
		var out: PackedStringArray = []
		for line in FileAccess.get_file_as_string(path).split("\n"):
			out.append(_uncommented(line))
		_code[path] = "\n".join(out)
	return _code[path]


static func _uncommented(line: String) -> String:
	if not line.contains("#"):
		return line
	var quote := ""
	var i := 0
	while i < line.length():
		var c := line[i]
		if quote != "":
			if c == "\\":
				i += 1
			elif c == quote:
				quote = ""
		elif c == "\"" or c == "'":
			quote = c
		elif c == "#":
			return line.substr(0, i)
		i += 1
	return line


## Every match of `pattern` in the scripts `paths`: [{"path", "line", "m": RegExMatch}].
static func find(pattern: String, paths: Array) -> Array:
	var re := RegEx.create_from_string(pattern)
	var out := []
	for p in paths:
		var text := code(p)
		for m in re.search_all(text):
			out.append({"path": p, "line": text.substr(0, m.get_start()).count("\n") + 1, "m": m})
	return out


## The body of function `name` in the first of `paths` that has one ("" when none has): its lines up to the next
## top-level declaration.
static func body(name: String, paths: Array) -> String:
	for p in paths:
		var text := code(p)
		var m := RegEx.create_from_string("(?m)^(static )?func %s\\(" % name).search(text)
		if m == null:
			continue
		var next := RegEx.create_from_string("(?m)^(static )?(func|var|const|signal|class) ").search(text, m.get_end())
		return text.substr(m.get_start(), (next.get_start() if next != null else text.length()) - m.get_start())
	return ""


## The strings a `match` in function `name` has an arm for: {text: true}. Only arms that are string literals.
static func match_arms(name: String, paths: Array) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("(?m)^\\t+((\"[A-Za-z_]+\"(, *)?)+):").search_all(body(name, paths)):
		for s in RegEx.create_from_string("\"([A-Za-z_]+)\"").search_all(m.get_string(1)):
			out[s.get_string(1)] = true
	return out
