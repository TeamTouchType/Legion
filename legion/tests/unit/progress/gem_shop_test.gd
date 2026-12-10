extends GdUnitTestSuite
## The gem shop's packs and purchase (owner, 10 Dec 2026, batch b, #35; GemShop): data-driven packs (data/gem_shop.json:
## 1,000 / 5,000 MOST POPULAR / 10,000 BEST VALUE, display prices), and buying one adds its gems to the real total at
## once (no payment yet).

const PATH := "user://test_gem_shop.cfg"


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func test_the_packs_come_from_the_data_file() -> void:
	var packs := GemShop.packs()
	assert_int(packs.size()).is_equal(3)
	assert_array(packs.map(func(p): return int(p["gems"]))).is_equal([1000, 5000, 10000])
	assert_array(packs.map(func(p): return String(p["price"]))).is_equal(["$4.99", "$19.99", "$34.99"])
	assert_array(packs.map(func(p): return String(p["ribbon"]))).is_equal(["", "popular", "value"])
	assert_array(packs.map(func(p): return bool(p["featured"]))).is_equal([false, true, false])
	assert_array(packs.map(func(p): return int(p["pile"]))).is_equal([1, 3, 5])
	assert_str(GemShop.footer()).is_not_empty()


func test_bonus_pills_read_as_the_design() -> void:
	var packs := GemShop.packs()
	assert_str(GemShop.bonus_text(packs[0])).is_empty()
	assert_str(GemShop.bonus_text(packs[1])).is_equal("+20% bonus gems")
	assert_str(GemShop.bonus_text(packs[2])).is_equal("+43% bonus gems")


func test_buying_a_pack_adds_its_gems_at_once() -> void:
	# Arrange
	GemBank.add(36)
	var rev := GemBank.revision
	# Act
	var r := GemShop.buy(GemShop.packs()[1])
	# Assert: the real total, saved; every top bar sees the change (revision)
	assert_dict(r).is_equal({"gems": 5000, "before": 36, "total": 5036})
	assert_int(GemBank.total()).is_equal(5036)
	assert_int(GemBank.revision).is_greater(rev)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(5036)
	# A second purchase pays again (packs are not one-off)
	assert_int(int(GemShop.buy(GemShop.packs()[0])["total"])).is_equal(6036)


func test_a_pack_without_gems_adds_nothing() -> void:
	var r := GemShop.buy({"gems": 0})
	assert_int(int(r["gems"])).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)


func test_the_purchase_cue_is_registered() -> void:
	assert_bool(Sfx.NAMES.has("gem_purchase")).is_true()
	# The owner's chosen takes (10 Dec 2026 b): the purchase jingle and the bag rattle on continue.
	assert_bool(Sfx.has_asset("gem_purchase")).is_true()
	assert_bool(Sfx.NAMES.has("gem_pouch")).is_true()
	assert_bool(Sfx.has_asset("gem_pouch")).is_true()
