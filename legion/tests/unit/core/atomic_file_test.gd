extends GdUnitTestSuite
## AtomicFile: a write stopped after any of its steps leaves the old or the new content readable, files left by the
## writers of releases up to 0.8.26 are recovered, and a damaged or locked file never costs more than it must.

const DIR := "user://test_atomic"
const PATH := DIR + "/store.json"
const CFG := DIR + "/store.cfg"
const OLD := {"v": "old"}
const NEW := {"v": "new"}


func before_test() -> void:
	after_test()
	DirAccess.make_dir_recursive_absolute(DIR)


func after_test() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for d in DirAccess.get_directories_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(d))
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(DIR)


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _names() -> Array:
	return Array(DirAccess.get_files_at(DIR))


# ---------------------------------------------------------------- whole writes

func test_a_write_replaces_the_file_and_leaves_nothing_beside_it() -> void:
	assert_int(AtomicFile.write_json(PATH, OLD)).is_equal(OK)
	assert_int(AtomicFile.write_json(PATH, NEW)).is_equal(OK)
	assert_dict(AtomicFile.read_json(PATH)).is_equal(NEW)
	assert_array(_names()).is_equal(["store.json"])


func test_a_write_without_its_folder_is_reported() -> void:
	assert_int(AtomicFile.write_text(DIR + "/none/store.json", "x")).is_not_equal(OK)


func test_a_write_keeps_every_character() -> void:
	assert_int(AtomicFile.write_text(PATH, "Ünï — 龍\n")).is_equal(OK)
	assert_str(AtomicFile.read_text(PATH)).is_equal("Ünï — 龍\n")


# ---------------------------------------------------------------- a write stopped after each step

func test_stopped_before_anything_reached_the_temp_file_the_old_content_stays() -> void:
	AtomicFile.write_json(PATH, OLD)
	_put(PATH + ".tmp", "")
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)


func test_stopped_halfway_through_the_temp_file_the_old_content_stays() -> void:
	AtomicFile.write_json(PATH, OLD)
	_put(PATH + ".tmp", "{\"v\": \"ne")
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)


func test_stopped_before_the_swap_the_old_content_stays_and_the_next_write_works() -> void:
	AtomicFile.write_json(PATH, OLD)
	assert_int(AtomicFile._write_temp(PATH, JSON.stringify(NEW))).is_equal(OK)
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)
	assert_int(AtomicFile.write_json(PATH, {"v": "next"})).is_equal(OK)
	assert_dict(AtomicFile.read_json(PATH)).is_equal({"v": "next"})
	assert_array(_names()).is_equal(["store.json"])


## Windows: Godot deletes the old file, then moves the new one.
func test_stopped_between_delete_and_move_the_new_content_is_read() -> void:
	AtomicFile.write_json(PATH, OLD)
	AtomicFile._write_temp(PATH, JSON.stringify(NEW))
	DirAccess.remove_absolute(PATH)
	assert_bool(AtomicFile.exists(PATH)).is_true()
	assert_dict(AtomicFile.read_json(PATH)).is_equal(NEW)
	assert_array(_names()).is_equal(["store.json"])


## The same, and the next thing that happens is a write that fails: the only copy must not be overwritten first.
func test_a_write_after_that_stop_keeps_the_content_until_it_is_replaced() -> void:
	AtomicFile._write_temp(PATH, JSON.stringify(NEW))
	AtomicFile.recover(PATH)
	_put(PATH + ".tmp", "{\"v\": \"la")
	assert_dict(AtomicFile.read_json(PATH)).is_equal(NEW)


func test_a_first_write_stopped_halfway_reads_as_nothing() -> void:
	_put(PATH + ".tmp", "{\"v\": \"ne")
	assert_object(AtomicFile.read_json(PATH)).is_null()
	assert_int(AtomicFile.write_json(PATH, NEW)).is_equal(OK)
	assert_dict(AtomicFile.read_json(PATH)).is_equal(NEW)


func test_a_failed_swap_is_reported_and_keeps_the_old_content() -> void:
	DirAccess.make_dir_recursive_absolute(PATH)   # a folder of that name: the rename can not succeed
	assert_int(AtomicFile.write_json(PATH, NEW)).is_not_equal(OK)
	DirAccess.remove_absolute(PATH)
	# The old file was gone in that case; the content is still there to be read.
	assert_dict(AtomicFile.read_json(PATH)).is_equal(NEW)


func test_a_temp_file_that_can_not_be_made_is_reported_and_the_old_content_stays() -> void:
	AtomicFile.write_json(PATH, OLD)
	DirAccess.make_dir_recursive_absolute(PATH + ".tmp")
	assert_int(AtomicFile.write_json(PATH, NEW)).is_not_equal(OK)
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)


# ---------------------------------------------------------------- files of releases up to 0.8.26

## Their queue writer moved the old file to .bak, then the temp file in: stopped in between, .bak is the whole one.
func test_an_old_backup_is_restored_and_wins_over_a_partial_temp_file() -> void:
	_put(PATH + ".bak", JSON.stringify(OLD))
	_put(PATH + ".tmp", "{half")
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)
	assert_array(_names()).is_equal(["store.json"])


func test_a_backup_left_beside_the_file_never_comes_back() -> void:
	_put(PATH, JSON.stringify(OLD))
	_put(PATH + ".bak", JSON.stringify({"v": "ancient"}))
	assert_dict(AtomicFile.read_json(PATH)).is_equal(OLD)
	AtomicFile.write_json(PATH, NEW)
	assert_array(_names()).is_equal(["store.json"])


func test_a_truncated_file_reads_as_null_and_can_be_set_aside() -> void:
	_put(PATH, "{\"v\": \"ol")
	assert_object(AtomicFile.read_json(PATH)).is_null()
	AtomicFile.set_aside(PATH)
	AtomicFile.write_json(PATH, NEW)
	assert_str(FileAccess.get_file_as_string(PATH + ".corrupt")).is_equal("{\"v\": \"ol")


# ---------------------------------------------------------------- removing and listing

func test_a_removed_file_does_not_come_back_from_its_leftovers() -> void:
	AtomicFile.write_json(PATH, OLD)
	_put(PATH + ".tmp", JSON.stringify(NEW))
	_put(PATH + ".bak", JSON.stringify(OLD))
	AtomicFile.remove(PATH)
	assert_bool(AtomicFile.exists(PATH)).is_false()
	assert_array(_names()).is_empty()


func test_the_list_includes_files_whose_write_was_cut_short() -> void:
	AtomicFile.write_json(DIR + "/a.json", OLD)
	_put(DIR + "/b.json.tmp", JSON.stringify(NEW))
	_put(DIR + "/c.json.bak", JSON.stringify(OLD))
	_put(DIR + "/d.txt", "")
	assert_array(Array(AtomicFile.files(DIR, ".json"))).is_equal(["a.json", "b.json", "c.json"])
	assert_array(Array(AtomicFile.files(DIR + "/none", ".json"))).is_empty()


# ---------------------------------------------------------------- ConfigFiles

func test_update_config_changes_only_the_named_keys() -> void:
	AtomicFile.update_config(CFG, "a", {"x": 1, "y": [1, "two"]})
	AtomicFile.update_config(CFG, "b", {"x": true})
	AtomicFile.update_config(CFG, "a", {"x": 2})
	var cf := AtomicFile.read_config(CFG)
	assert_int(cf.get_value("a", "x")).is_equal(2)
	assert_array(cf.get_value("a", "y")).is_equal([1, "two"])
	assert_bool(cf.get_value("b", "x")).is_true()


func test_update_config_writes_what_config_file_would() -> void:
	var cf := ConfigFile.new()
	cf.set_value("a", "x", {"k": "Ünï"})
	cf.set_value("b", "y", 0.35)
	cf.save(DIR + "/engine.cfg")
	AtomicFile.update_config(CFG, "a", {"x": {"k": "Ünï"}})
	AtomicFile.update_config(CFG, "b", {"y": 0.35})
	assert_str(FileAccess.get_file_as_string(CFG)).is_equal(FileAccess.get_file_as_string(DIR + "/engine.cfg"))


func test_update_config_keeps_what_can_be_read_of_a_truncated_file() -> void:
	_put(CFG, "[progress]\n\ngems=2480\nspent=300\n\n[ui]\n\nwindow_mode=\"bord")
	assert_int(AtomicFile.update_config(CFG, "ui", {"fast_anim": true})).is_equal(OK)
	var cf := AtomicFile.read_config(CFG)
	assert_int(cf.get_value("progress", "gems")).is_equal(2480)
	assert_int(cf.get_value("progress", "spent")).is_equal(300)
	assert_bool(cf.get_value("ui", "fast_anim")).is_true()
	assert_str(FileAccess.get_file_as_string(CFG + ".corrupt")).contains("bord")
