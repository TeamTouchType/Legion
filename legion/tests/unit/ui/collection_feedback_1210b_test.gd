extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026, batch b (design/owner-feedback-2026-12-10b.md), group D3:
##   #39 the credits name each tool, service or library once (every CC BY attribution kept)
##   #40 the search, filters and sort centred between the top bar and the lists' clip edge, on every page with them
##   #43 the default sort reads "Default"
##   #44 the Decks page's sort is the card lists' Sort box
##   #45 more room between the deck preview's fan, boxes and charts (and it still fits)
##   #46 the deck preview's three cards are the deck's highest attackers / defenders
##   #47 the undo toast's Undo button sits inside the toast's rounded end
##   #48 the undo toast stays while the pointer is over it
## Uses the test deck file and the test settings file only.


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	DeckListScreen._focus_next = ""
	CardDB.ensure_loaded()


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	DeckListScreen._focus_next = ""
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


## `c` laid out in a 1600 x 1000 host (the game's layout frame).
func _laid_out(c: Control) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		await get_tree().process_frame
	return c


# ---------------------------------------------------------------- #39 credits

## Every text the credits print, joined.
func _credits_text() -> String:
	var cv: Control = auto_free(MainMenu.credits_view())
	var out: Array = []
	_collect(cv, out)
	return "\n".join(out)


func _collect(n: Node, out: Array) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	for c in n.get_children():
		_collect(c, out)


func test_39_each_tool_service_and_library_is_named_once() -> void:
	var t := _credits_text()
	for name in ["GPT Image", "ElevenLabs", "game-icons.net", "Lucide", "ambientCG", "Godot Engine", "GodotSteam",
			"SIL Open Font License"]:
		assert_int(t.count(name)).override_failure_message("%s named %d times" % [name, t.count(name)]).is_equal(1)
	# No dated card art batches.
	assert_bool(t.contains("Art for")).is_false()
	assert_bool(t.contains("November 2026")).is_false()


## The game-icons.net glyphs of the CREDITS.md file tables as [icon, author] (Legion's own aside).
func _glyph_rows() -> Array:
	var md := FileAccess.get_file_as_string("res://assets/CREDITS.md")
	assert_str(md).is_not_empty()
	var rows: Array = []
	var in_icons := false
	for line in md.split("\n"):
		if line.begins_with("## "):
			in_icons = line.contains("game-icons.net")
			continue
		if not in_icons or not line.begins_with("| ") or line.begins_with("| File") or line.begins_with("|---"):
			continue
		var cells := Array(line.split("|")).map(func(c): return String(c).strip_edges()).filter(func(c): return c != "")
		var author := String(cells[cells.size() - 1])
		if author == "Legion":
			continue
		rows.append([String(cells[cells.size() - 2]).split(" (")[0], author])
	return rows


func test_39_every_game_icons_glyph_keeps_its_cc_by_attribution() -> void:
	var t := _credits_text()
	var rows := _glyph_rows()
	assert_int(rows.size()).is_greater_equal(19)   # 13 status glyphs (+2 fallbacks) and 6 effect glyphs
	assert_bool(t.contains("CC BY 3.0")).is_true()
	for r in rows:
		var author := String(r[1])
		var icon := String(r[0])
		assert_bool(t.contains(author + ":")).override_failure_message("author missing: " + author).is_true()
		# The icon is listed in its author's run (up to the next "Name:").
		var run := t.substr(t.find(author + ":"))
		run = run.substr(0, run.find(".") if run.find(".") > 0 else run.length())
		assert_bool(run.replace("-", " ").contains(icon.replace("-", " "))).override_failure_message("%s missing from %s's run: %s" % [icon, author, run]).is_true()


func test_39_credits_md_has_one_row_per_tool() -> void:
	var md := FileAccess.get_file_as_string("res://assets/CREDITS.md")
	var table: Array = []
	for line in md.split("\n"):
		if line.begins_with("## "):
			break
		if line.begins_with("| ") and not line.begins_with("| Asset"):
			table.append(line)
	for tool in ["GPT Image", "ElevenLabs Sound Effects", "game-icons.net", "Lucide", "ambientCG"]:
		var n := table.filter(func(l): return String(l).contains(tool)).size()
		assert_int(n).override_failure_message("%s in %d rows" % [tool, n]).is_equal(1)


# ---------------------------------------------------------------- #40 the filter row centred

func test_40_the_row_top_is_the_filter_gap_under_the_top_bar() -> void:
	assert_float(CollectionUi.TOP - GiltTopBar.H).is_equal(float(CardBrowser.FILTER_GAP))
	assert_float(CollectionUi.PANEL_TOP).is_equal(CollectionUi.TOP)


## Gap over the row (from the top bar's foot) and under it (to the clip edge of the list under it).
func _gaps(row: Control, clip: Control) -> Vector2:
	var r := row.get_global_rect()
	return Vector2(r.position.y - GiltTopBar.H, clip.get_global_rect().position.y - r.end.y)


func test_40_card_list_row_is_centred_between_the_top_bar_and_the_grid_clip() -> void:
	var s: CardListScreen = await _laid_out(CardListScreen.new())
	var g := _gaps(s.browser.search, s.browser.scroll)
	assert_float(g.x).is_equal_approx(CardBrowser.FILTER_GAP, 0.5)
	assert_float(g.y).is_equal_approx(g.x, 0.5)
	# The Sort box shares the row's band.
	var so := s.browser.sort_opt.get_global_rect()
	assert_float(so.position.y).is_equal_approx(s.browser.search.get_global_rect().position.y, 0.5)
	assert_float(so.size.y).is_equal_approx(CardBrowser.FILTER_H, 0.5)


func test_40_deck_builder_row_is_centred_between_the_top_bar_and_the_grid_clip() -> void:
	var db: DeckBuilder = await _laid_out(DeckBuilder.new())
	var g := _gaps(db.browser.search, db.browser.scroll)
	assert_float(g.x).is_equal_approx(CardBrowser.FILTER_GAP, 0.5)
	assert_float(g.y).is_equal_approx(g.x, 0.5)


func test_40_decks_page_row_is_centred_and_its_tiles_rest_where_the_cards_do() -> void:
	DeckStore.save_deck("A", [1, 1, 1])
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	var area := s.find_child("DeckArea", true, false) as Control
	var g := _gaps(s.search, area)
	assert_float(g.x).is_equal_approx(CardBrowser.FILTER_GAP, 0.5)
	assert_float(g.y).is_equal_approx(g.x, 0.5)
	# The first tile at the card lists' first-card height: switching tabs moves nothing.
	var cl: CardListScreen = await _laid_out(CardListScreen.new())
	var first_card := cl.browser.cell_widget(int(cl.browser.visible_ids()[0])).get_global_rect().position.y
	var first_tile := (s.tiles()[0] as Control).get_global_rect().position.y
	assert_float(first_tile).is_equal_approx(first_card, 1.0)
	# The panel's top is the row's.
	assert_float(s.panel.get_global_rect().position.y).is_equal_approx(s.search.get_global_rect().position.y, 0.5)


# ---------------------------------------------------------------- #43 / #44 the sort boxes

func test_43_the_default_sort_reads_default() -> void:
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.default_sort = "index"
	b.build()
	assert_str(b.sort_opt.get_item_text(b.sort_opt.selected)).is_equal("Default")
	assert_str(String(b.sort_opt.get_item_metadata(b.sort_opt.selected))).is_equal("index")
	for i in b.sort_opt.item_count:
		assert_str(b.sort_opt.get_item_text(i)).is_not_equal("Sort")


func test_44_the_decks_sort_is_the_card_lists_sort_box() -> void:
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	var cl: CardListScreen = await _laid_out(CardListScreen.new())
	var a: OptionButton = s.sort_select
	var b: OptionButton = cl.browser.sort_opt
	assert_object(a).is_instanceof(OptionButton)
	assert_str(String(a.name)).is_equal("Sort")
	# The sort glyph before the order, the same face, size, box and chevron.
	assert_object(a.find_child("SortGlyph", false, false)).is_not_null()
	assert_object(a.get_theme_font("font")).is_same(b.get_theme_font("font"))
	assert_int(a.get_theme_font_size("font_size")).is_equal(b.get_theme_font_size("font_size"))
	assert_float(a.size.y).is_equal_approx(b.size.y, 0.5)
	var sa := a.get_theme_stylebox("normal") as StyleBoxFlat
	var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
	assert_float(sa.content_margin_left).is_equal(sb.content_margin_left)
	assert_object(sa.bg_color).is_equal(sb.bg_color)
	assert_object(sa.border_color).is_equal(sb.border_color)
	# No "Sort" caption beside it (the card list has none).
	var filters := s.find_child("Filters", true, false)
	assert_array(filters.find_children("*", "Label", false, false).map(func(l): return (l as Label).text)).not_contains(["Sort"])
	# It still sorts and remembers.
	DeckStore.save_deck("A", [1])
	var i := DeckStore.sort_keys().find(DeckStore.SORT_NAME)
	a.select(i)
	a.item_selected.emit(i)
	assert_str(DeckStore.sort_mode()).is_equal(DeckStore.SORT_NAME)


# ---------------------------------------------------------------- #45 the preview pane's spacing

func test_45_the_preview_shares_its_spare_room_between_fan_boxes_and_charts() -> void:
	CollectionFx.begin()
	CollectionFx.own([1], 3)   # a complete deck (Basic Units are bought since 11 Dec 2026): the composition shows
	DeckStore.save_deck("A", [1, 1, 1])
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	var p := s.panel
	var fan := p.find_child("KeyCards", true, false) as Control
	var boxes: Control = p._boxes
	var charts: Control = p._charts
	var fan_boxes := boxes.get_global_rect().position.y - fan.get_global_rect().end.y
	var boxes_charts := charts.get_global_rect().position.y - boxes.get_global_rect().end.y
	var foot := p.edit_button.get_global_rect().position.y - charts.get_global_rect().end.y
	# Before #45: 10 px fan to boxes, 24 px boxes to charts, and the rest (~90 px) dead under the charts.
	assert_float(fan_boxes).is_greater(24.0)
	assert_float(boxes_charts).is_greater(28.0)
	assert_float(foot).is_less(70.0)
	# The spare room in the set shares: the foot keeps the largest, the fan's gap the smallest.
	var share := func(n: String) -> float: return (p.find_child(n, true, false) as Control).size.y
	assert_float(share.call("FootGap")).is_greater(share.call("BoxesGap"))
	assert_float(share.call("BoxesGap")).is_greater(share.call("FanGap"))


func test_45_the_preview_still_fits_with_a_three_line_description_and_a_record() -> void:
	CollectionFx.begin()
	CollectionFx.own([1, 36], 3)   # a complete deck (card collection, 10 Dec 2026): the composition shows
	DeckStore.save_deck("A", [1, 1, 1, 36])
	var long := "A long description that runs well past one line of the panel, so it wraps; and then it carries on " \
		+ "for a second line and a third line of text to fill the panel's description to its limit."
	DeckStore.set_description("A", long)
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	s.panel.show_deck(s.shown_decks()[0], {"w": 3, "l": 2, "last": 1}, false)
	for i in 3:
		await get_tree().process_frame
	# Nothing spills: Copy / Delete end inside the panel, and the panel ends at the page's foot.
	var pr := s.panel.get_global_rect()
	assert_float(pr.end.y).is_less_equal(CollectionUi.PANEL_BOTTOM + 0.5)
	assert_float(s.panel.delete_button.get_global_rect().end.y).is_less_equal(pr.end.y - 10.0)
	CollectionFx.end()


# ---------------------------------------------------------------- #46 the three preview cards

## A card def for the order rules (only the fields they read).
func _d(id: int, cat: String, atk, def, cost = 1) -> Dictionary:
	return {"id": id, "category": cat, "atk": atk, "def": def, "cost": cost}


func test_46_units_rank_by_their_higher_stat_then_atk_then_cost() -> void:
	var big_def := _d(1, "unit", 6, 20)
	var big_atk := _d(2, "unit", 18, 4)
	var tie_atk := _d(3, "unit", 20, 2)      # max 20 like big_def, but the higher ATK
	var tie_cost := _d(4, "unit", 20, 2, 3)  # the same stats as tie_atk, dearer
	assert_bool(DeckFacts.showcase_before(big_def, big_atk)).is_true()     # 20 > 18
	assert_bool(DeckFacts.showcase_before(tie_atk, big_def)).is_true()     # ties: the higher ATK
	assert_bool(DeckFacts.showcase_before(tie_cost, tie_atk)).is_true()    # then the dearer
	# A unit with stats leads any card without them, however many copies; Basic units come last.
	var spell := _d(5, "spell", null, null, 4)
	var basic := _d(6, "basic_unit", 30, 30)
	assert_bool(DeckFacts.showcase_before(big_atk, spell, 1, 3)).is_true()
	assert_bool(DeckFacts.showcase_before(spell, basic)).is_true()
	assert_bool(DeckFacts.showcase_before(big_atk, basic)).is_true()


## Collectible, enabled non-basic units, by id.
func _units() -> Array:
	return CardDB.all().filter(func(d): return String(d["category"]) == "unit" and d["atk"] != null \
		and d["def"] != null and not CardDB.is_disabled(int(d["id"])))


func test_46_the_preview_shows_the_deck_s_three_strongest_units() -> void:
	var units := _units()
	units.sort_custom(func(a, b): return maxi(int(a["atk"]), int(a["def"])) < maxi(int(b["atk"]), int(b["def"])))
	var weak: Array = units.slice(0, 3).map(func(d): return int(d["id"]))
	var strong: Array = units.slice(units.size() - 3).map(func(d): return int(d["id"]))
	var spell := int(CardDB.all().filter(func(d): return String(d["category"]) == "spell" and not CardDB.is_disabled(int(d["id"])))[0]["id"])
	# The weak units come in three copies each (the old rule showed the most copied first), a spell four.
	var cards: Array = []
	for id in weak:
		cards += [id, id, id]
	cards += [spell, spell, spell, spell]
	cards += strong
	var want := strong.duplicate()
	want.sort_custom(func(a, b): return DeckFacts.showcase_before(CardDB.get_def(a), CardDB.get_def(b)))
	assert_array(DeckFacts.showcase(cards, 3)).is_equal(want)
	# The Decks page fans exactly those, the strongest in the middle on top.
	DeckStore.save_deck("Strong", cards)
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	# (The deck file may carry old ids forward to their current ones: the panel's own copy of the deck is the truth.)
	var held: Array = s.panel.deck["cards"]
	var top: Array = DeckFacts.showcase(held, 3)
	var shown: Array = s.panel.key_cards().map(func(w): return int((w as CardWidget).view["id"]))
	assert_int(shown.size()).is_equal(3)
	# Built in slot order [second, third, first]: the first (strongest) is added last, on top in the middle.
	assert_array(shown).is_equal([top[1], top[2], top[0]])
	for id in top:
		assert_int(DeckFacts.showcase_tier(CardDB.get_def(int(id)))).is_equal(0)


func test_46_a_deck_without_units_still_shows_its_cards() -> void:
	var spells: Array = CardDB.all().filter(func(d): return String(d["category"]) == "spell" and not CardDB.is_disabled(int(d["id"]))) \
		.slice(0, 2).map(func(d): return int(d["id"]))
	assert_int(DeckFacts.showcase(spells, 3).size()).is_equal(2)


# ---------------------------------------------------------------- #47 / #48 the undo toast

func _toast() -> DeckUndoToast:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var t := DeckUndoToast.new()
	host.add_child(t)
	return t


func test_47_the_undo_button_sits_inside_the_toast_s_rounded_end() -> void:
	var t := _toast()
	t.show_removed(_units()[0]["id"], "Some Card")
	for i in 2:
		await get_tree().process_frame
	var tr := t.get_global_rect()
	var b := t.undo_button() as GiltButton
	var br := b.get_global_rect()
	# A pill (its ends half circles) inset equally from the toast's top, bottom and right edges: concentric with the
	# toast's rounded end, so it never crosses the curved border.
	assert_float(b.corner).is_equal(br.size.y / 2.0)
	assert_float(br.position.y - tr.position.y).is_equal_approx(DeckUndoToast.BUTTON_INSET, 0.5)
	assert_float(tr.end.y - br.end.y).is_equal_approx(DeckUndoToast.BUTTON_INSET, 0.5)
	assert_float(tr.end.x - br.end.x).is_equal_approx(DeckUndoToast.BUTTON_INSET, 0.5)
	var toast_r := float((t.get_theme_stylebox("panel") as StyleBoxFlat).corner_radius_top_right)
	assert_float(toast_r).is_equal_approx(tr.size.y / 2.0, 0.5)
	# The button's end circle lies inside the toast's: same centre, smaller radius.
	var c_toast := Vector2(tr.end.x - toast_r, tr.get_center().y)
	var c_btn := Vector2(br.end.x - b.corner, br.get_center().y)
	assert_float(c_toast.distance_to(c_btn)).is_less(0.6)
	assert_float(b.corner).is_less(toast_r)


func test_48_hovering_the_toast_stops_its_clock_and_leaving_resumes_it() -> void:
	var t := _toast()
	var over := [false]
	t.pointer_over = func() -> bool: return over[0]
	t.show_removed(1, "Basic Mage")
	t._process(1.0)
	assert_float(t.time_left()).is_equal_approx(DeckUndoToast.LIFE_S - 1.0, 0.001)
	# Over it: the clock stands still, however long the pointer rests there.
	over[0] = true
	for i in 20:
		t._process(1.0)
	assert_bool(t.hovered()).is_true()
	assert_bool(t.visible).is_true()
	assert_float(t.time_left()).is_equal_approx(DeckUndoToast.LIFE_S - 1.0, 0.001)
	# Away again: it runs on.
	over[0] = false
	t._process(0.5)
	assert_bool(t.hovered()).is_false()
	assert_float(t.time_left()).is_equal_approx(DeckUndoToast.LIFE_S - 1.5, 0.001)


func test_48_the_pointer_catching_a_fading_toast_brings_it_back() -> void:
	var t := _toast()
	var over := [false]
	t.pointer_over = func() -> bool: return over[0]
	t.show_removed(1, "Basic Mage")
	t._process(DeckUndoToast.LIFE_S + 0.1)   # the fade out begins
	assert_bool(t._closing).is_true()
	over[0] = true
	t._process(0.016)
	assert_bool(t._closing).is_false()
	await await_millis(int((DeckUndoToast.FADE_S * 1.5 + 0.2) * 1000))
	assert_bool(t.visible).is_true()
	assert_float(t.modulate.a).is_equal_approx(1.0, 0.01)
	# Leaving gives it at least RESUME_S before it fades.
	over[0] = false
	t._process(0.016)
	assert_float(t.time_left()).is_greater_equal(DeckUndoToast.RESUME_S - 0.02)


func test_48_moving_onto_the_undo_button_does_not_count_as_leaving() -> void:
	# The cause (seen in a windowed run on Godot 4.7): the toast gets mouse_exited when the pointer goes onto its Undo
	# button, which takes the pointer itself; the old hover flag followed the toast's own signals, so the clock ran on
	# and the toast faded under a pointer resting on Undo.
	var t := _toast()
	t.show_removed(1, "Basic Mage")
	t.mouse_entered.emit()
	t._process(0.016)
	t.mouse_exited.emit()
	t.undo_button().mouse_entered.emit()
	var left := t.time_left()
	for i in 10:
		t._process(1.0)
	assert_bool(t.hovered()).is_true()
	assert_bool(t.visible).is_true()
	assert_float(t.time_left()).is_equal_approx(left, 0.001)
	# Off the button and out of the toast: it runs on.
	t.undo_button().mouse_exited.emit()
	t._process(0.5)
	assert_bool(t.hovered()).is_false()


## Card collection (10 Dec 2026, evening): an incomplete deck's preview lists the missing cards in the composition's
## place, and the panel still fits with a three-line description and a record.
func test_incomplete_deck_preview_lists_the_missing_cards_and_still_fits() -> void:
	# Arrange: nothing owned, five different cards missing
	CollectionFx.begin()
	var ids := []
	for d in CardDB.collectible():
		if not CardCollection.is_free(int(d["id"])) and not CardDB.is_disabled(int(d["id"])):
			ids.append(int(d["id"]))
		if ids.size() == 5:
			break
	DeckStore.save_deck("A", ids + [ids[0]])
	DeckStore.set_description("A", "A long description that runs well past one line of the panel, so it wraps; and then " \
		+ "it carries on for a second line and a third line of text to fill the panel's description to its limit.")
	# Act
	var s: DeckListScreen = await _laid_out(DeckListScreen.new())
	s.panel.show_deck(s.shown_decks()[0], {"w": 3, "l": 2, "last": 1}, false)
	for i in 3:
		await get_tree().process_frame
	# Assert
	assert_bool(s.panel.missing.visible).is_true()
	assert_int(s.panel.missing.missing_count()).is_equal(6)
	var want := CardCollection.buy_price(ids[0], 1)   # ids[0]'s second copy costs more when it is a Unit
	for id in ids:
		want += CardCollection.buy_price(id, 0)
	assert_int(s.panel.missing.total_price()).is_equal(want)
	assert_bool(s.panel.stats().visible).is_false()
	var pr := s.panel.get_global_rect()
	assert_float(pr.end.y).is_less_equal(CollectionUi.PANEL_BOTTOM + 0.5)
	assert_float(s.panel.delete_button.get_global_rect().end.y).is_less_equal(pr.end.y - 10.0)
