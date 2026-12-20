extends GdUnitTestSuite
## O28 (owner, 7 Dec 2026): a chosen reward of the rewards page's Chosen list is the card it was about as a
## small card with a badge saying what happened to it (added, upgraded, removed, basic units changed).
## Story: design/ui-feedback-2026-12-07.md O28.


func _named(id: int) -> String:
	return String(CardDB.get_def(id)["name"])


func _first_id(category: String) -> int:
	for d in CardDB.all():
		if String(d.get("category", "")) == category and CardOffers.is_offerable(int(d["id"])):
			return int(d["id"])
	return -1


func test_entry_of_reads_every_kind_of_change() -> void:
	# Arrange
	var unit := _first_id("unit")
	var spell := _first_id("spell")
	var basic := Series.basic_for("Water", "Mage")
	var stamp: Dictionary = CardStamps.defs()[0]
	var cases := [
		["Drafted %s" % _named(unit), "draft", "added", unit],
		["Added %s" % _named(spell), "add", "added", spell],
		["Duplicated %s" % _named(unit), "duplicate", "added", unit],
		["Removed %s" % _named(spell), "remove", "removed", spell],
		["Added another %s" % Series.basic_label(basic), "extra_basic", "added", basic],
		["Changed 3 basic units to %s" % Series.basic_label(basic), "basic", "changed", basic],
		["Upgraded %s: %s" % [_named(unit), String(stamp["name"])], "upgrade", "upgraded", unit],
	]
	for c in cases:
		# Act
		var e := ChosenReward.entry_of(String(c[0]))
		# Assert
		assert_str(String(e["kind"])).override_failure_message(String(c[0])).is_equal(String(c[1]))
		assert_str(String(e["change"])).override_failure_message(String(c[0])).is_equal(String(c[2]))
		assert_int(int(e["id"])).override_failure_message(String(c[0])).is_equal(int(c[3]))
	assert_array(ChosenReward.entry_of(String(cases[6][0]))["upgrades"]).is_equal([String(stamp["key"])])


func test_basic_unit_label_finds_the_card_of_that_type() -> void:
	for t in ["Water", "Fire"]:
		var id := Series.basic_for(t, "Mage")
		assert_int(ChosenReward.card_id(Series.basic_label(id))).is_equal(id)


func test_unknown_card_has_no_id_and_no_card_face() -> void:
	# Arrange / Act
	var c: ChosenReward = auto_free(ChosenReward.new("Drafted No Such Card Anywhere"))
	# Assert
	assert_int(int(c.entry["id"])).is_equal(-1)
	assert_bool(c.card.view.is_empty()).is_true()


func test_each_change_has_its_own_badge_and_a_removed_card_is_greyed() -> void:
	# Arrange
	var unit := _first_id("unit")
	var added: ChosenReward = auto_free(ChosenReward.new("Drafted %s" % _named(unit)))
	var removed: ChosenReward = auto_free(ChosenReward.new("Removed %s" % _named(unit)))
	# Assert
	assert_str(added.badge.name).is_equal("Badge_added")
	assert_str(removed.badge.name).is_equal("Badge_removed")
	assert_str(added.badge.icon).is_not_equal(removed.badge.icon)
	assert_float(removed.card.modulate.v).is_less(added.card.modulate.v)
	assert_int(int(added.card.view["id"])).is_equal(unit)


func test_upgraded_card_shows_the_new_upgrade() -> void:
	var unit := _first_id("unit")
	var stamp: Dictionary = CardStamps.defs()[0]
	var c: ChosenReward = auto_free(ChosenReward.new("Upgraded %s: %s" % [_named(unit), String(stamp["name"])]))
	assert_array(c.card.view.get("upgrades", [])).is_equal([String(stamp["key"])])
	assert_str(c.badge.name).is_equal("Badge_upgraded")


func test_card_keeps_its_small_size_in_the_list() -> void:
	# Arrange
	var flow: HFlowContainer = auto_free(HFlowContainer.new())
	flow.size = Vector2(SeriesPanel.INNER_W, 200)
	add_child(flow)
	var c := ChosenReward.new("Drafted %s" % _named(_first_id("unit")))
	flow.add_child(c)
	# Act
	await await_idle_frame()
	await await_idle_frame()
	# Assert: the small card, the badge standing out of its top right corner
	assert_vector(c.card.size).is_equal(ChosenReward.CARD)
	assert_float(c.badge.get_rect().end.x).is_greater(c.card.get_rect().end.x)
	assert_float(c.badge.position.y).is_less(c.card.position.y)
