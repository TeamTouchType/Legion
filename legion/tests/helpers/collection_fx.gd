class_name CollectionFx
extends RefCounted
## Test fixture for the card collection (design/card-collection.md): custom decks hold a card only as often as copies
## are owned, so tests of the deck builder and the collection screens own the copies they need. begin() points
## CardCollection at a file of its own (emptied), own() / own_every() write copies straight into it, end() removes it.
##
##   func before_test() -> void:
##       CollectionFx.begin()
##       CollectionFx.own_every(3)
##   func after_test() -> void:
##       CollectionFx.end()

const PATH := "user://test_collection_fx.json"


## Starts every test from an empty collection in PATH.
static func begin() -> void:
	CardCollection.PATH = PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	CardCollection.reset_cache()


## Removes the fixture's file and puts CardCollection back on its automated-run file.
static func end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	CardCollection.PATH = CardCollection.TEST_PATH
	CardCollection.reset_cache()


## Owns `n` more copies of each card in `ids` in variant `key` (CardCollection variant keys: "common", "holo",
## "alt_super" ...).
static func own(ids: Array, n: int = 1, key: String = "common") -> void:
	var st := CardCollection.snapshot()
	var p := CardCollection.variant_parts(key)
	var at: int = (st["copies"] as Array).size()
	for id in ids:
		for i in n:
			at += 1
			st["copies"].append({"uid": "fx%d" % at, "id": int(id), "finish": p["finish"], "art": p["art"],
				"alt_rarity": p["alt_rarity"], "t": 1, "src": "grant"})
	_write(st)


## Owns `n` copies of every collectible card that is not free.
static func own_every(n: int = 3) -> void:
	var ids := []
	for d in CardDB.collectible():
		if not CardCollection.is_free(int(d["id"])):
			ids.append(int(d["id"]))
	own(ids, n)


## Sets card `id`'s mastery counters (plays, wins).
static func set_mastery(id: int, plays: int, wins: int = 0) -> void:
	var st := CardCollection.snapshot()
	st["mastery"][str(id)] = {"plays": plays, "wins": wins}
	_write(st)


static func _write(st: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()
	CardCollection.reset_cache()
	CardCollection.revision += 1
