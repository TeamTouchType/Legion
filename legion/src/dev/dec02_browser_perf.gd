extends Node
## Development-only timing of CardBrowser filtering (owner playtest, 2 Dec 2026: "the card list sometimes
## lags on the search, especially when clearing filters or backspacing text"). Launched with
##   godot --path legion -- --dec02-perf=<absolute dir>
## Opens the card list, then the deck builder, then a standalone pool browser (the Add a card reward's
## list), and on each times a script of filter changes: typing "dragon" a letter at a time, backspacing it
## away, a category filter, a cost filter, Clear filters, and a sort change. Per step it records the
## synchronous filter time and the time to the next drawn frame (vsync off, uncapped). Writes
## `browser_perf.json` and prints a table.

var main: Node
var out_dir: String
var rows: Array = []


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._show_card_list()
	await _frames(10)
	await _script("card_list", (main.menu as CardListScreen).browser)
	main._show_deck_builder()
	await _frames(10)
	await _script("deck_builder", (main.menu as DeckBuilder).browser)
	# The Add a card reward's list: a pool browser of every collectible card.
	main._clear_screens()
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_child(holder)
	var b := CardBrowser.new(true)
	b.pool = CardDB.collectible().map(func(d): return int(d["id"]))
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(b)
	await _frames(10)
	await _script("pool_browser", b)
	_finish()


func _script(label: String, b: CardBrowser) -> void:
	await _frames(5)
	var base := await _idle_frame()
	var word := "dragon"
	for i in word.length():
		await _step(label, "type '%s'" % word.substr(0, i + 1), b, func(): b.set_query(word.substr(0, i + 1)), base)
	for i in range(word.length() - 1, -1, -1):
		await _step(label, "backspace to '%s'" % word.substr(0, i), b, func(): b.set_query(word.substr(0, i)), base)
	await _step(label, "category Spell", b, func(): b.set_filter("category", ["spell"]), base)
	await _step(label, "cost 2 AP", b, func(): b.set_filter("cost", ["ap:2"]), base)
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_few_results.png" % label))
	await _step(label, "clear filters", b, func(): b.clear_filters(), base)
	await _step(label, "type 'a'", b, func(): b.set_query("a"), base)
	await _step(label, "clear text", b, func(): b.set_query(""), base)
	if b.sort_opt != null:
		await _step(label, "sort Name", b, func(): _pick(b, b.sort_opt, 1), base)
		await _step(label, "clear filters (re-sort)", b, func(): b.clear_filters(), base)


func _pick(_b: CardBrowser, o: OptionButton, i: int) -> void:
	o.select(i)
	o.item_selected.emit(i)


## Frame time with nothing changing (subtracted from nothing; reported for reference).
func _idle_frame() -> int:
	var t0 := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	return Time.get_ticks_usec() - t0


func _step(label: String, what: String, b: CardBrowser, fn: Callable, base: int) -> void:
	await RenderingServer.frame_post_draw
	var t0 := Time.get_ticks_usec()
	fn.call()
	var t1 := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var t2 := Time.get_ticks_usec()
	var row := {"screen": label, "step": what, "sync_ms": (t1 - t0) / 1000.0, "to_frame_ms": (t2 - t0) / 1000.0,
		"idle_frame_ms": base / 1000.0, "shown": b.visible_count()}
	rows.append(row)
	print("%-13s %-26s sync %7.2f ms   to frame %7.2f ms   shown %d" % [label, what, row["sync_ms"], row["to_frame_ms"], row["shown"]])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish() -> void:
	var sums := {}
	for r in rows:
		var k := String(r["screen"])
		if not sums.has(k):
			sums[k] = {"n": 0, "sync": 0.0, "frame": 0.0, "max_frame": 0.0}
		sums[k]["n"] += 1
		sums[k]["sync"] += float(r["sync_ms"])
		sums[k]["frame"] += float(r["to_frame_ms"])
		sums[k]["max_frame"] = maxf(sums[k]["max_frame"], float(r["to_frame_ms"]))
	for k in sums:
		print("SUMMARY %-13s mean sync %.2f ms, mean to frame %.2f ms, worst to frame %.2f ms" % [k,
			sums[k]["sync"] / sums[k]["n"], sums[k]["frame"] / sums[k]["n"], sums[k]["max_frame"]])
	var f := FileAccess.open(out_dir.path_join("browser_perf.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows, "summary": sums}, "  "))
	f.close()
	print("DEC02 PERF DONE")
	get_tree().quit()
