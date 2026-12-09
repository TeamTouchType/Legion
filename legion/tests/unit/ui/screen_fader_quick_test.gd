extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "the transition animation between decks and cards should be faster, I like the fade
## but speed it up, same with the animation to that page from the menu". ScreenFader's quick fade: about half the
## full fade, each half snappy (0.15-0.2 s), the full fade unchanged, and the black rect fades back in after the
## new screen's long first frame instead of spending that frame on the fade.


func _host() -> Control:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	return host


func _alpha(host: Control) -> float:
	var r := host.get_node_or_null("ScreenFade") as ColorRect
	return r.color.a if r != null else -1.0


func test_quick_fade_halves_are_snappy_and_about_half_the_full_fade() -> void:
	# Arrange / Act
	var q := ScreenFader.durations(true, false)
	var full := ScreenFader.durations(false, false)
	# Assert: each half 0.15-0.2 s, the whole well under the full fade's.
	assert_float(float(q[0])).is_between(0.15, 0.2)
	assert_float(float(q[2])).is_between(0.15, 0.2)
	var q_total := float(q[0]) + float(q[1]) + float(q[2])
	var full_total := float(full[0]) + float(full[1]) + float(full[2])
	assert_float(q_total).is_less_equal(full_total * 0.5)
	# The full fade (into and out of games) is unchanged.
	assert_array(full).is_equal([ScreenFader.OUT_TIME, ScreenFader.HOLD_TIME, ScreenFader.IN_TIME])
	assert_float(ScreenFader.OUT_TIME).is_equal_approx(0.35, 0.0001)
	assert_float(ScreenFader.IN_TIME).is_equal_approx(0.55, 0.0001)


func test_quick_fade_under_reduce_motion_is_shorter_still() -> void:
	var q := ScreenFader.durations(true, false)
	var qr := ScreenFader.durations(true, true)
	assert_float(float(qr[0])).is_less(float(q[0]))
	assert_float(float(qr[2])).is_less(float(q[2]))


func test_quick_fade_swaps_once_under_black_and_ends() -> void:
	# Arrange
	var host := _host()
	var f := ScreenFader.new()
	var seen := []
	var swap := func():
		seen.append(_alpha(host))
	# Act
	f.fade(host, swap, true)
	# Assert
	assert_bool(f.busy).is_true()
	assert_bool(f.quick).is_true()
	f.fade(host, swap, true)   # ignored while busy
	var t := 0
	while f.busy and t < 200:
		await await_millis(10)
		t += 1
	assert_bool(f.busy).is_false()
	assert_array(seen).has_size(1)
	assert_float(float(seen[0])).is_equal_approx(1.0, 0.001)   # swapped while fully black
	await await_idle_frame()
	assert_object(host.get_node_or_null("ScreenFade")).is_null()


func test_fade_back_waits_out_a_long_swap_frame() -> void:
	# Arrange: a swap that takes 300 ms (the card list building its cards), longer than the quick fade back in.
	var host := _host()
	var f := ScreenFader.new()
	var swap := func():
		OS.delay_msec(300)
	# Act
	f.fade(host, swap, true)
	while _alpha(host) < 1.0 and f.busy:
		await await_idle_frame()
	# The long frame passes: the black rect is still fully up (the fade back has not been skipped).
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_float(_alpha(host)).is_equal_approx(1.0, 0.001)
	var t := 0
	var mid := false
	while f.busy and t < 200:
		await await_millis(10)
		t += 1
		var a := _alpha(host)
		if a > 0.05 and a < 0.95:
			mid = true   # a visible step of the fade back in
	assert_bool(f.busy).is_false()
	assert_bool(mid).is_true()


func test_full_fade_is_not_quick() -> void:
	var host := _host()
	var f := ScreenFader.new()
	f.fade(host, func(): pass)
	assert_bool(f.quick).is_false()
	var t := 0
	while f.busy and t < 300:
		await await_millis(10)
		t += 1
	assert_bool(f.busy).is_false()


func test_card_art_warms_on_worker_threads_and_is_held() -> void:
	# Batch 4: the Decks page warms every card's art so the first switch to Cards is not spent loading it.
	# Arrange / Act
	CollectionUi.warm_card_art(true)
	var t := 0
	while CollectionUi.warm_art_counts().y > 0 and t < 600:
		await await_millis(10)
		t += 1
	# Assert: every card with art is held, nothing left pending, and a later load() is the same texture.
	var want := {}
	for d in CardDB.all():
		var p := CardArt.path_for(int(d["id"]))
		if ResourceLoader.exists(p):
			want[p] = true
	assert_int(CollectionUi.warm_art_counts().y).is_equal(0)
	assert_int(CollectionUi.warm_art_counts().x).is_equal(want.size())
	var first: String = want.keys()[0]
	assert_object(load(first)).is_same(CollectionUi._art_held[first])
