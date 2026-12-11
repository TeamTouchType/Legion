extends GdUnitTestSuite
## Owner, 11 Dec 2026 (group J): "Removing a card from your deck should animate it fading and growing to the left
## similar to the add to deck animation". The removed copy leaves as a card over its old place that grows, drifts
## left and fades over the add's FLY_TIME, then frees itself; the deck drops the copy at once (counts, tiles, Undo
## stay exact under quick removals); reduced motion removes with no animation.

var _backup: String = ""
var _had_file: bool = false
var _reduce: bool
var _fast: bool


func before_test() -> void:
	_had_file = FileAccess.file_exists(DeckStore.PATH)
	_backup = FileAccess.get_file_as_string(DeckStore.PATH) if _had_file else ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))
	CollectionFx.begin()
	CollectionFx.own_every(3)
	_reduce = UIStyle.reduce_motion
	_fast = UIStyle.fast_anim
	UIStyle.reduce_motion = false
	UIStyle.fast_anim = false


func after_test() -> void:
	UIStyle.reduce_motion = _reduce
	UIStyle.fast_anim = _fast
	CardInspector.close_all()
	CollectionFx.end()
	if _had_file:
		var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
		f.store_string(_backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _unit() -> int:
	for d in CardDB.collectible():
		if String(d["category"]) == "unit" and not CardDB.is_disabled(int(d["id"])) and not CardCollection.is_free(int(d["id"])):
			return int(d["id"])
	return -1


## A laid-out builder (1600 x 1000) holding `n` copies of `id`, with `id` shown.
func _builder(id: int, n: int) -> DeckBuilder:
	var db := DeckBuilder.new()
	db.size = Vector2(1600, 1000)
	add_child(db)
	auto_free(db)
	db.add_card(id, n)
	db._select(id)
	for i in 3:
		await get_tree().process_frame
	return db


func _fx_leaving(db: DeckBuilder) -> Array:
	return db._fx_layer.get_children().filter(func(c): return c.has_meta("leaving") and not c.is_queued_for_deletion())


func test_the_removed_copy_grows_drifts_left_fades_and_is_freed() -> void:
	var id := _unit()
	var db: DeckBuilder = await _builder(id, 2)
	var tile: Control = db.deck_tiles_of(id)[1]
	var r := tile.get_global_rect()
	assert_float(r.size.x).is_greater(0.0)
	assert_bool(db.ui_remove()).is_true()
	# The deck drops the copy at once; one card leaves in its place.
	assert_int(int(db.counts[id])).is_equal(1)
	assert_int(db.deck_tiles_of(id).size()).is_equal(1)
	var leaving := db.leaving_cards()
	assert_int(leaving.size()).is_equal(1)
	var g: CardWidget = leaving[0]
	assert_bool(g.get_parent() == db._fx_layer).is_true()
	assert_int(g.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_vector(g.get_global_rect().position).is_equal_approx(r.position, Vector2(1, 1))
	assert_vector(g.size).is_equal_approx(r.size, Vector2(1, 1))
	var x0 := g.position.x
	await get_tree().create_timer(DeckBuilder.FLY_TIME * 0.4).timeout
	assert_bool(is_instance_valid(g)).is_true()
	assert_float(g.modulate.a).is_less(1.0)
	assert_float(g.modulate.a).is_greater(0.0)
	assert_float(g.scale.x).is_greater(1.05)
	assert_float(g.position.x).is_less(x0 - 10.0)
	var mid_a := g.modulate.a
	var mid_s := g.scale.x
	var mid_x := g.position.x
	await get_tree().create_timer(DeckBuilder.FLY_TIME * 0.3).timeout
	assert_float(g.modulate.a).is_less(mid_a)
	assert_float(g.scale.x).is_greater(mid_s)
	assert_float(g.position.x).is_less(mid_x)
	await get_tree().create_timer(DeckBuilder.FLY_TIME * 0.3 + 0.2).timeout
	assert_bool(is_instance_valid(g)).is_false()
	assert_int(_fx_leaving(db).size()).is_equal(0)
	assert_int(db.count_text().to_int()).is_equal(1)


func test_a_quick_double_removal_is_exact_and_leaves_no_ghosts() -> void:
	var id := _unit()
	var db: DeckBuilder = await _builder(id, 2)
	assert_bool(db.ui_remove()).is_true()
	assert_bool(db.ui_remove()).is_true()
	assert_bool(db.ui_remove()).is_false()   # none left: no third removal, no third card leaving
	assert_int(int(db.counts.get(id, 0))).is_equal(0)
	assert_object(db.deck_widget(id)).is_null()
	assert_int(db.deck_tiles().size()).is_equal(0)
	assert_str(db.count_text()).is_equal("0")
	assert_int(db.leaving_cards().size()).is_equal(2)
	# Undo while they are still leaving: both copies back, in the deck's grid (not the leaving cards).
	db.undo_toast.undo_button().pressed.emit()
	assert_int(int(db.counts[id])).is_equal(2)
	assert_int(db.deck_tiles_of(id).size()).is_equal(2)
	assert_str(db.count_text()).is_equal("2")
	for t in db.deck_tiles_of(id):
		assert_bool(t.has_meta("leaving")).is_false()
		assert_float((t as Control).modulate.a).is_equal(1.0)
	await get_tree().create_timer(DeckBuilder.FLY_TIME + 0.2).timeout
	assert_int(_fx_leaving(db).size()).is_equal(0)
	assert_int(db.deck_tiles().size()).is_equal(2)
	assert_str(db.count_text()).is_equal("2")


func test_the_leaving_card_wears_the_removed_copys_variant_and_the_rest_keep_theirs() -> void:
	var id := _unit()
	CollectionFx.own([id], 1, "holo")
	var db := DeckBuilder.new()
	db.size = Vector2(1600, 1000)
	add_child(db)
	auto_free(db)
	db.add_card(id, 1, "common")
	db.add_card(id, 1, "holo")
	db.add_card(id, 1, "common")
	db._select(id)
	for i in 3:
		await get_tree().process_frame
	var keys: Array = db.variants[id]
	var at := keys.find("holo")
	assert_int(at).is_greater_equal(0)
	var tile: DeckCardGrid.Tile = db.deck_tiles_of(id)[at]
	assert_str(tile.variant).is_equal("holo")
	var holo_view: Dictionary = tile.view.duplicate()
	assert_bool(db.ui_remove(at)).is_true()
	var g: CardWidget = db.leaving_cards()[0]
	assert_bool(g.view.hash() == holo_view.hash()).is_true()
	assert_array(db.variants[id]).is_equal(["common", "common"])
	for t in db.deck_tiles_of(id):
		assert_str((t as DeckCardGrid.Tile).variant).is_equal("common")
	db.undo_toast.undo_button().pressed.emit()
	assert_array(db.variants[id]).contains(["holo"])
	var shown: Array = db.deck_tiles_of(id).map(func(t): return (t as DeckCardGrid.Tile).variant)
	assert_array(shown).is_equal(db.variants[id])


func test_reduced_motion_removes_at_once_with_nothing_leaving() -> void:
	var id := _unit()
	var db: DeckBuilder = await _builder(id, 2)
	UIStyle.reduce_motion = true
	assert_bool(db.ui_remove()).is_true()
	assert_int(int(db.counts[id])).is_equal(1)
	assert_int(db.deck_tiles_of(id).size()).is_equal(1)
	assert_int(db.leaving_cards().size()).is_equal(0)
	assert_int(_fx_leaving(db).size()).is_equal(0)
