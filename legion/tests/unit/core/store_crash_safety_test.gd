extends GdUnitTestSuite
## The stores on AtomicFile: renaming a deck is one write, a record cut short by an older release is set aside instead of
## being overwritten, a save whose replacement was cut short is still listed, and a deleted one stays deleted.

const SaveFixture := preload("res://tests/helpers/save_fixture.gd")
const DIR := "user://test_crash_safety"

var _was := {}


func before_test() -> void:
	CardDB.ensure_loaded()
	_was = {"decks": DeckStore.PATH, "stats": PlayerStats.PATH, "history": RunHistory.PATH, "saves": SeriesStore.DIR}
	DirAccess.make_dir_recursive_absolute(DIR)
	DeckStore.PATH = DIR + "/decks.json"
	PlayerStats.PATH = DIR + "/stats.json"
	RunHistory.PATH = DIR + "/history.json"
	SeriesStore.DIR = DIR + "/saves"
	PlayerStats.forget()
	RunHistory.forget()


func after_test() -> void:
	DeckStore.PATH = _was["decks"]
	PlayerStats.PATH = _was["stats"]
	RunHistory.PATH = _was["history"]
	SeriesStore.DIR = _was["saves"]
	PlayerStats.forget()
	RunHistory.forget()
	for d in [DIR + "/saves", DIR]:
		if DirAccess.dir_exists_absolute(d):
			for f in DirAccess.get_files_at(d):
				DirAccess.remove_absolute(d.path_join(f))
			DirAccess.remove_absolute(d)


func _put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_renaming_a_deck_is_one_write() -> void:
	DeckStore.save_deck("Other", [1])
	DeckStore.save_deck("Old name", [1, 1, 2], "words")
	var created := _created_of("Old name")
	var writes := DeckStore.revision
	assert_bool(DeckStore.rename_deck("Old name", "New name")).is_true()
	assert_int(DeckStore.revision - writes).is_equal(1)
	assert_array(DeckStore.list().map(func(d): return d["name"])).is_equal(["Other", "New name"])
	assert_array(DeckStore.list()[1]["cards"]).is_equal([1, 1, 2])
	assert_str(DeckStore.description_of("New name")).is_equal("words")
	assert_int(_created_of("New name")).is_equal(created)


func test_a_truncated_record_is_kept_beside_the_new_one() -> void:
	for path in [DeckStore.PATH, PlayerStats.PATH, RunHistory.PATH]:
		_put(path, "[{\"name\": \"Cut sh")
	DeckStore.save_deck("New", [1])
	PlayerStats.save()
	RunHistory.save()
	for path in [DeckStore.PATH, PlayerStats.PATH, RunHistory.PATH]:
		assert_str(FileAccess.get_file_as_string(path + ".corrupt")).override_failure_message(path).contains("Cut sh")
		assert_object(AtomicFile.read_json(path)).override_failure_message(path).is_not_null()


func test_a_series_save_cut_short_on_windows_is_listed_and_a_deleted_one_is_not() -> void:
	var text := SaveFixture.text("0.8.26", "series/bot_rewards.json")
	var id := String(JSON.parse_string(text)["save_id"])
	var path := "%s/%s.json" % [SeriesStore.DIR, id]
	_put(path + ".tmp", text)   # the old file deleted, the new one not yet moved in
	assert_array(SeriesStore.list().map(func(e): return e["id"])).is_equal([id])
	assert_object(SeriesStore.load_series(id)).is_not_null()
	_put(path + ".tmp", text)
	SeriesStore.delete(id)
	assert_array(SeriesStore.list()).is_empty()


## Switching accounts: the record that becomes active must be on disk before its set-aside copy goes.
func test_an_account_switch_that_can_not_save_keeps_the_set_aside_record() -> void:
	PlayerStats.use_account("a".repeat(32))
	PlayerStats.record_series("steam", true, [2, 0])
	PlayerStats.use_account("b".repeat(32))
	var waiting := PlayerStats.stash_path("a".repeat(32))
	assert_bool(FileAccess.file_exists(waiting)).is_true()
	DirAccess.remove_absolute(PlayerStats.PATH)
	DirAccess.make_dir_recursive_absolute(PlayerStats.PATH)   # a folder of that name: the save fails
	PlayerStats.use_account("a".repeat(32))
	DirAccess.remove_absolute(PlayerStats.PATH)
	var kept: Variant = AtomicFile.read_json(waiting)
	if kept == null:
		kept = AtomicFile.read_json(PlayerStats.PATH)
	assert_int((kept["series"] as Array).size()).is_equal(1)


func _created_of(deck_name: String) -> int:
	return int(DeckStore.list().filter(func(d): return d["name"] == deck_name)[0]["created"])
