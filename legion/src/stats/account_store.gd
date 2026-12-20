class_name AccountStore
extends RefCounted
## A JSON file with records of one player (PlayerStats, RunHistory): read once, then kept in memory; written whole with
## AtomicFile; owned by one Steam account at a time, so two accounts on one computer never mix.

## The record changed (saved, replaced or dropped from memory).
signal changed

## The file. Tests point it elsewhere and call forget().
var path: String
## Goes up with every change.
var revision: int = 0
var _cache: Dictionary = {}


func _init(p_path: String) -> void:
	path = p_path


# ------------------------------------------------------------------ overridden

## A record with nothing in it. Every record has "account".
func empty() -> Dictionary:
	return {"account": ""}


## A checked copy of `d`, whatever it is. `own`: it was read from this computer's file.
func clean(d: Variant, _own: bool) -> Dictionary:
	return d if d is Dictionary else empty()


## True when cleaning file content `raw` gave it something that has to be kept.
func needs_save(_raw: Dictionary) -> bool:
	return false


## Two records of the same player as one; `a` is this computer's. The shared parts merge the same in any order.
func merge(a: Dictionary, _b: Dictionary) -> Dictionary:
	return a


## The part of a record every computer of the player holds (the cloud copy).
func shared(d: Dictionary) -> Dictionary:
	return d


## Equal for records with equal shared parts.
func signature(d: Dictionary) -> String:
	return JSON.stringify(shared(d), "", true).sha256_text()


# ------------------------------------------------------------------ the file

## The record. Change it in place, then save().
func data() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var raw: Variant = AtomicFile.read_json(path)
	if not (raw is Dictionary) and AtomicFile.exists(path):
		AtomicFile.set_aside(path)   # the next save replaces it
	_cache = clean(raw, true)
	if raw is Dictionary and needs_save(raw):
		save()
	return _cache


func save() -> void:
	revision += 1
	if AtomicFile.write_json(path, data()) != OK:
		push_warning("AccountStore: cannot write %s" % path)
	changed.emit()


## Replaces the record (after a cloud merge) and saves it.
func replace(d: Dictionary) -> void:
	_cache = clean(d, false)
	save()


## Drops what is in memory: the file was replaced.
func forget() -> void:
	_cache = {}
	revision += 1
	changed.emit()


## Deletes the record and every other account's (tests and dev drivers; the player has no such button).
func clear() -> void:
	forget()
	var stem := path.get_file().get_basename() + "_"
	for f in AtomicFile.files(path.get_base_dir(), ".json"):
		if f.begins_with(stem):
			AtomicFile.remove(path.get_base_dir().path_join(f))
	AtomicFile.remove(path)


# ------------------------------------------------------------------ accounts

## Makes `hash` (a Steam-ID hash, "" for none) the owner. A record nobody owns yet becomes theirs; another account's is set
## aside in a file of its own, and theirs, if this computer has one, comes back.
func use_account(account_hash: String) -> void:
	if account_hash == "":
		return
	var d := data()
	var owner := String(d["account"])
	if owner == account_hash:
		return
	if owner == "":
		d["account"] = account_hash
		save()
		return
	if AtomicFile.write_json(stash_path(owner), d) != OK:
		return   # the record in use is the only copy: keep it
	_cache = clean(AtomicFile.read_json(stash_path(account_hash)), true)
	_cache["account"] = account_hash
	save()
	AtomicFile.remove(stash_path(account_hash))   # after the save: it was the only copy until then


## Where account `hash`'s record waits while another account is in use.
func stash_path(account_hash: String) -> String:
	return "%s_%s.json" % [path.get_basename(), account_hash.substr(0, 32)]


# ------------------------------------------------------------------ checks on values from a file or the cloud

## `v` as a whole number from `lo` to `hi`; `lo` when it is no number.
static func whole(v: Variant, lo: int, hi: int) -> int:
	return clampi(int(v), lo, hi) if (v is int or v is float) else lo


## `v` cut to `n` characters; "" when it is no text.
static func text(v: Variant, n: int) -> String:
	return String(v).substr(0, n) if v is String else ""


## `v` when it is `shortest` to `longest` lowercase hex digits, else "".
static func hex(v: Variant, longest: int, shortest: int = 1) -> String:
	if not (v is String) or String(v).length() > longest or String(v).length() < shortest:
		return ""
	for ch in String(v):
		if not ch in "0123456789abcdef":
			return ""
	return String(v)
