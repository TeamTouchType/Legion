extends GdUnitTestSuite
## CardIcons (owner feedback of 7 Dec 2026, DL2 / O21 / O23): the race, type and category glyphs alone (no
## pennant, no ring, no card border), square, transparent, cached; the Warrior helmet centred in its square.


func _alpha_box(img: Image, floor_a: float = 0.5) -> Rect2i:
	var x0 := img.get_width()
	var y0 := img.get_height()
	var x1 := -1
	var y1 := -1
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a >= floor_a:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _image(t: Texture2D) -> Image:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


func test_every_race_type_and_category_has_a_square_icon() -> void:
	var all: Array = []
	for r in CardIcons.RACES:
		all.append(["race " + r, CardIcons.race(r)])
	for t in CardIcons.TYPES:
		all.append(["type " + t, CardIcons.type(t)])
	for c in CardIcons.CATEGORIES + ["basic_unit"]:
		all.append(["category " + c, CardIcons.category(c)])
	for e in all:
		var t: Texture2D = e[1]
		assert_object(t).override_failure_message("no icon for %s" % e[0]).is_not_null()
		if t != null:
			assert_int(t.get_width()).override_failure_message("%s is not square" % e[0]).is_equal(t.get_height())


func test_every_race_and_type_in_the_database_has_an_icon() -> void:
	var missing := []
	for c in CardDB.all():
		var race := String(c.get("race", ""))
		var type := String(c.get("type", ""))
		if race != "" and CardIcons.race(race) == null:
			missing.append("race " + race)
		if type != "" and CardIcons.type(type) == null:
			missing.append("type " + type)
	assert_array(missing).is_empty()


func test_names_match_case_insensitively_and_unknown_is_null() -> void:
	assert_object(CardIcons.race("warrior")).is_same(CardIcons.race("Warrior"))
	assert_object(CardIcons.type("FIRE")).is_same(CardIcons.type("Fire"))
	assert_object(CardIcons.category("Spell")).is_same(CardIcons.category("spell"))
	assert_object(CardIcons.race("")).is_null()
	assert_object(CardIcons.type("")).is_null()
	assert_object(CardIcons.category("nonsense")).is_null()


func test_icons_are_cached() -> void:
	assert_object(CardIcons.category("arcane")).is_same(CardIcons.category("arcane"))
	assert_object(CardIcons.race("God")).is_same(CardIcons.race("God"))


func test_icons_have_transparent_corners() -> void:
	for t in [CardIcons.race("God"), CardIcons.type("Water"), CardIcons.category("trap")]:
		var img := _image(t)
		var w := img.get_width() - 1
		var h := img.get_height() - 1
		for p in [Vector2i(0, 0), Vector2i(w, 0), Vector2i(0, h), Vector2i(w, h)]:
			assert_float(img.get_pixelv(p).a).is_less(0.05)


## G9: the category icons are in the category's colour (Fusion purple, Arcane blue).
func test_category_icons_take_the_category_colour() -> void:
	var fusion := _mean_colour(_image(CardIcons.category("fusion")))
	var arcane := _mean_colour(_image(CardIcons.category("arcane")))
	assert_bool(fusion.r > fusion.g and fusion.b > fusion.g).is_true()   # purple
	assert_bool(arcane.b > arcane.r and arcane.b > arcane.g).is_true()   # blue
	assert_float(arcane.r).is_less(fusion.r)


func _mean_colour(img: Image) -> Color:
	var acc := Vector3.ZERO
	var n := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				acc += Vector3(c.r, c.g, c.b)
				n += 1.0
	acc /= maxf(1.0, n)
	return Color(acc.x, acc.y, acc.z)


## O21 regression: the Warrior helmet sat ~10% left of centre in its square (stray specks widened the trim
## box). Its solid glyph is now centred within 2% of the side, as every race glyph is.
func test_race_glyphs_are_centred() -> void:
	for r in CardIcons.RACES:
		var img := _image(CardIcons.race(r))
		var box := _alpha_box(img)
		var cx := float(box.position.x) + float(box.size.x) / 2.0
		var cy := float(box.position.y) + float(box.size.y) / 2.0
		var side := float(img.get_width())
		assert_float(absf(cx - side / 2.0)).override_failure_message("%s off centre by %.1f px" % [r, cx - side / 2.0]).is_less(side * 0.02)
		assert_float(absf(cy - side / 2.0)).override_failure_message("%s off centre (y) by %.1f px" % [r, cy - side / 2.0]).is_less(side * 0.02)
