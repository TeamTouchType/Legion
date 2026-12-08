extends GdUnitTestSuite
## Owner, 8 Dec 2026: the category icons are the owner's own pictures (~/Pictures/legion/card-elements/category-icons,
## baked by tools/bake_category_icons.py), the same size everywhere: every icon a 256 px square whose drawn glyph
## is GLYPH_H px tall, centred; the draft's category banners and rows show them in their own colours.
## Owner, 8 Dec 2026 (later): the icons other than the units were too small; they are all the same height now. An icon
## too wide for the square at that height (the trap) spans the full width instead.

const SIDE := 256
const GLYPH_H := 200
## Owner, 8 Dec 2026 (later): the spell icon still looked smaller: most of its height is the star's thin points, so it
## is drawn OPTICAL times taller than the others (tools/bake_category_icons.py OPTICAL; the most its square allows) with
## its strokes a little thicker (THICKEN), to match their visible bodies ("definitely smaller than the swords").
const OPTICAL := {"spell": 1.28}
const CATS := ["unit", "basic_unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]


func _image(t: Texture2D) -> Image:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _alpha_box(img: Image) -> Rect2i:
	var r := img.get_used_rect()   # pixels with alpha above zero
	return r


func test_every_category_icon_is_the_same_height_and_centred() -> void:
	for c in CATS:
		# Arrange
		var img := _image(CardIcons.category(c))
		# Act
		var box := _alpha_box(img)
		# Assert
		assert_vector(Vector2(img.get_size())).override_failure_message("%s is not %d px square" % [c, SIDE]).is_equal(Vector2(SIDE, SIDE))
		var want := roundi(GLYPH_H * float(OPTICAL.get(c, 1.0)))
		if box.size.x >= SIDE - 2:
			assert_int(box.size.y).override_failure_message("%s glyph spans %s" % [c, box.size]).is_greater(GLYPH_H * 85 / 100)
		else:
			assert_int(box.size.y).override_failure_message("%s glyph spans %s" % [c, box.size]).is_between(want - 2, want + 2)
		var off := Vector2(box.get_center()) - Vector2(SIDE, SIDE) / 2.0
		assert_float(off.length()).override_failure_message("%s off centre by %s" % [c, off]).is_less(3.0)


func test_draft_category_row_shows_the_category_icon() -> void:
	for c in ["unit", "spell", "trap", "power", "extra"]:
		# Arrange / Act
		var row: RewardRow = auto_free(DeckSelectView.CategoryRow.new(c, c.capitalize(), 2, [Color.BLACK, Color.BLACK, Gilt.GOLD, Gilt.IVORY]))
		# Assert
		assert_object(row.icon_tex).override_failure_message("row %s" % c).is_same(CardIcons.category(c))


## Owner, 8 Dec 2026: the Draft a card pennants show no fan of card backs and no "3 offers" count.
func test_draft_pennant_draws_no_card_fan_or_offers_count() -> void:
	# Arrange
	var b: CategoryBanner = auto_free(CategoryBanner.new("unit", "Unit", 3))
	var src: String = (b.get_script() as GDScript).source_code
	# Assert: the fan and the count are gone from the pennant's drawing.
	assert_bool(b.has_method("_fan")).is_false()
	assert_bool(src.contains("\"%d offers\"")).is_false()
	assert_bool(src.contains("CardBack.")).is_false()
