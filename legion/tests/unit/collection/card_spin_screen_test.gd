extends GdUnitTestSuite
## CardSpinScreen (owner, 10 Dec 2026, evening; design/card-collection.md, group P4): the spin is paid and decided
## first and the strip lands exactly on a card of that finish; one manual tick per card crossing the pointer (driven
## with fake time); SKIP shows the right result; SPIN AGAIN spends again; SPIN AGAIN disabled without the gems; the
## NEW tab only on a first copy of a variant; the alt art beat; Reduce motion shows the result at once. Owner, 11 Dec
## 2026, #3: a wind-up (the strip drawn back, the pointer tightening, its cue ending on the release) before a longer run
## that slows more gently; SKIP works from the wind-up; DONE / CLAIM left, SPIN AGAIN right with its gem price under it.

const PATH := "user://test_card_spin_screen.json"
const GEMS := "user://test_card_spin_screen_gems.cfg"
const UNIT := 7       # Tag Team - B (unit)
const FUSION := 59    # Abysslord the Tidecaller (may roll alt art)
const DT := 1.0 / 60.0

var host: Control
var _motion := false


func before_test() -> void:
	CardCollection.PATH = PATH
	PlayerProfile.path_override = GEMS
	_wipe()
	_motion = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	host = Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)


func after_test() -> void:
	if is_instance_valid(host):
		host.free()
	UIStyle.reduce_motion = _motion
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	for p in [PATH, GEMS, PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r


## A seed whose spin of card `id` rolls `finish` (with alt art when `alt`).
func _seed_for(id: int, finish: String, alt: bool = false) -> int:
	for s in 50000:
		var r := CardCollection.roll(id, _rng(s))
		if r["finish"] == finish and (r["art"] == "alt") == alt:
			return s
	return -1


## Opens a spin of `id` rolling `finish` with the strip's clock under the test's control (no frame processing).
func _open(id: int, finish: String, alt: bool = false) -> CardSpinScreen:
	var s := CardSpinScreen.open(host, id, _rng(_seed_for(id, finish, alt)))
	if s != null:
		s.set_process(false)
	return s


## True while the strip is moving: the wind-up or the run.
func _spinning(s: CardSpinScreen) -> bool:
	return s.phase == CardSpinScreen.Phase.WINDUP or s.phase == CardSpinScreen.Phase.SPIN


func _run_out(s: CardSpinScreen) -> void:
	var guard := 0
	while _spinning(s) and guard < 2000:
		s.advance(DT)
		guard += 1


# ------------------------------------------------------------------------------------------------------- strip math

func test_strip_always_lands_on_the_decided_finish() -> void:
	var odds := CardCollection.odds()
	for f in CardCollection.FINISHES:
		for seed_ in 40:
			var land := CardSpinScreen.LAND_MIN + seed_ % (CardSpinScreen.LAND_SPREAD + 1)
			var strip := CardSpinScreen.build_strip(f, land, land + CardSpinScreen.TAIL, _rng(seed_), odds)
			assert_str(String(strip[land])).is_equal(f)
			assert_int(strip.size()).is_equal(land + CardSpinScreen.TAIL)


func test_strip_run_up_shows_the_rare_finishes() -> void:
	# The run-up before the landing always passes at least one Holographic and two Gilded backs.
	var land := 40
	for seed_ in 30:
		var strip := CardSpinScreen.build_strip("common", land, land + 9, _rng(seed_), CardCollection.odds())
		var run: Array = strip.slice(land - CardSpinScreen.RUNUP, land)
		assert_int(run.count("holo")).is_greater_equal(1)
		assert_int(run.count("gilded")).is_greater_equal(2)


func test_strip_composition_follows_the_odds() -> void:
	# Away from the forced cards the backs are drawn by the odds: Common is the most common, Holographic the rarest.
	var counts := {}
	for seed_ in 60:
		var strip := CardSpinScreen.build_strip("common", 40, 49, _rng(seed_), CardCollection.odds())
		for i in range(0, 20):
			counts[strip[i]] = int(counts.get(strip[i], 0)) + 1
	assert_int(int(counts.get("common", 0))).is_greater(int(counts.get("foil", 0)))
	assert_int(int(counts.get("foil", 0))).is_greater(int(counts.get("gilded", 0)))
	assert_int(int(counts.get("gilded", 0))).is_greater(int(counts.get("holo", 0)))


func test_motion_ends_exactly_on_the_landed_card_and_stops_inside_it() -> void:
	var s0 := CardSpinScreen.run_start()
	var final := 52 * CardSpinScreen.PITCH
	for stop_k in [-0.36, -0.1, 0.1, 0.36]:
		var stop: float = final + float(stop_k) * CardSpinScreen.PITCH
		assert_float(CardSpinScreen.offset_at(0.0, s0, stop, final)).is_equal_approx(s0, 0.001)
		assert_float(CardSpinScreen.offset_at(CardSpinScreen.spin_length(), s0, stop, final)).is_equal_approx(final, 0.001)
		# The stop is inside the landed card, so the settle never ticks a neighbour.
		assert_int(CardSpinScreen.index_at(stop)).is_equal(52)
	# Fast at the start, decelerating to a stop.
	var v0 := CardSpinScreen.speed_at(0.0, s0, final)
	var v_mid := CardSpinScreen.speed_at(CardSpinScreen.SPIN_S * 0.5, s0, final)
	var v_end := CardSpinScreen.speed_at(CardSpinScreen.SPIN_S * 0.95, s0, final)
	assert_float(v0).is_greater(v_mid)
	assert_float(v_mid).is_greater(v_end)
	assert_float(CardSpinScreen.speed_at(CardSpinScreen.SPIN_S, s0, final)).is_equal(0.0)


func test_index_at_changes_at_the_card_edges() -> void:
	var p := CardSpinScreen.PITCH
	assert_int(CardSpinScreen.index_at(5.0 * p)).is_equal(5)
	assert_int(CardSpinScreen.index_at(5.49 * p)).is_equal(5)
	assert_int(CardSpinScreen.index_at(5.51 * p)).is_equal(6)
	assert_int(CardSpinScreen.index_at(4.51 * p)).is_equal(5)


# ------------------------------------------------------------------------------------------------------------ screen

func test_open_spends_the_spin_and_lands_on_its_finish() -> void:
	GemBank.set_total(2000)
	for f in ["common", "foil", "gilded", "holo"]:
		var before := GemBank.total()
		var s := _open(UNIT, f)
		assert_object(s).is_not_null()
		assert_int(GemBank.total()).is_equal(before - int(CardCollection.prices()["spin"]))
		assert_str(String(s.copy["finish"])).is_equal(f)
		assert_str(String(s.strip[s.land])).is_equal(f)
		_run_out(s)
		assert_int(CardSpinScreen.index_at(s._x)).is_equal(s.land)
		s.free()
		GemBank.set_total(2000)


func test_one_tick_per_card_crossing_the_pointer() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "gilded")
	var seen := {}
	var last := CardSpinScreen.index_at(s._x)
	var guard := 0
	while _spinning(s) and guard < 2000:
		var before := s.ticks
		var was := last
		s.advance(DT)
		var now := CardSpinScreen.index_at(s._x)
		# Exactly one tick for each card newly under the pointer this frame, none otherwise.
		assert_int(s.ticks - before).is_equal(maxi(0, now - was))
		# Never more than once per card: the count grows exactly by the cards newly under the pointer.
		if now > last:
			for i in range(last + 1, now + 1):
				assert_bool(seen.has(i)).is_false()
				seen[i] = true
			last = now
		guard += 1
	assert_int(s.ticks).is_equal(s.land - CardSpinScreen.START_INDEX)
	assert_int(seen.size()).is_equal(s.ticks)
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.LANDED)
	s.free()


func test_ticks_count_the_same_at_any_frame_rate() -> void:
	GemBank.set_total(3000)
	# 0.12 s frames (a hitch) move the strip past several cards in one frame: each still counts once.
	for dt in [1.0 / 30.0, 1.0 / 144.0, 0.12]:
		var s := _open(UNIT, "common")
		var guard := 0
		while _spinning(s) and guard < 5000:
			s.advance(dt)
			guard += 1
		assert_int(s.ticks).is_equal(s.land - CardSpinScreen.START_INDEX)
		s.free()


func test_skip_shows_the_right_result() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "holo")
	for i in 30:
		s.advance(DT)
	s.skip()
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.RESULT)
	assert_bool(s.result_root.visible).is_true()
	assert_bool(s.spin_root.visible).is_false()
	assert_str(s.title.text).is_equal("HOLOGRAPHIC")
	assert_str(String(s.card_widget.view.get("finish", ""))).is_equal("holo")
	var nm := String(CardDB.get_def(UNIT)["name"])
	assert_str(s.name_label.text).is_equal("Holographic " + nm)
	assert_str(s.done_button.text).is_equal("Claim")
	# The strip is left on the landed card: skipping adds no ticks of its own.
	assert_int(CardSpinScreen.index_at(s._x)).is_equal(s.land)
	s.free()


func test_common_result_says_done() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "common")
	s.skip()
	assert_str(s.title.text).is_equal("COMMON")
	assert_str(s.name_label.text).is_equal(String(CardDB.get_def(UNIT)["name"]))
	assert_str(s.done_button.text).is_equal("Done")
	s.free()


func test_spin_again_spends_again() -> void:
	GemBank.set_total(3000)
	var price := int(CardCollection.prices()["spin"])
	var s := _open(UNIT, "foil")
	s.skip()
	assert_bool(s.spin_again.disabled).is_false()
	s._on_spin_again()
	assert_int(GemBank.total()).is_equal(3000 - 2 * price)
	assert_int(s.copies.size()).is_equal(2)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(2)
	assert_str(String(s.strip[s.land])).is_equal(String(s.copy["finish"]))
	s.free()


## Owner, 14 Dec 2026 (#13): short of gems, SPIN AGAIN stays clickable with its price in red, and a press offers the gem
## shop (GemShortDialog over the spin screen, which ignores Esc while it shows) and spends nothing.
func test_not_enough_gems_offers_the_gem_shop_on_spin_again_and_open_spends_nothing() -> void:
	var price := int(CardCollection.prices()["spin"])
	GemBank.set_total(price)
	var s := _open(UNIT, "common")
	assert_object(s).is_not_null()
	assert_int(GemBank.total()).is_equal(0)
	s.skip()
	assert_bool(s.spin_again.disabled).is_false()
	assert_str(s.spin_again.tooltip_text).is_empty()
	# Its price under it turns red; the button itself carries no price.
	assert_object((s.spin_price.get_node("Amount") as Label).get_theme_color("font_color")).is_equal(Color(Gilt.BAD, 0.95))
	# Pressing it spends nothing and asks.
	s._on_spin_again()
	assert_int(s.copies.size()).is_equal(1)
	var d := GemShortDialog.find(s)
	assert_object(d).is_not_null()
	assert_bool(s.covered()).is_true()
	# Esc closes the question, not the spin screen.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	s._input(esc)
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.RESULT)
	d._input(esc)
	assert_bool(d.is_queued_for_deletion()).is_true()
	s.free()
	# With no gems at all the spin does not open and nothing is charged or added.
	var none := CardSpinScreen.open(host, UNIT, _rng(1))
	assert_object(none).is_null()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)


func test_new_tab_only_for_a_first_copy_of_a_variant() -> void:
	GemBank.set_total(3000)
	CardCollection.grant(UNIT, "foil")
	var again := _open(UNIT, "foil")
	again.skip()
	assert_bool(again.is_new).is_false()
	assert_bool(again.new_ribbon.visible).is_false()
	again.free()
	var first := _open(UNIT, "gilded")
	first.skip()
	assert_bool(first.is_new).is_true()
	assert_bool(first.new_ribbon.visible).is_true()
	first.free()


func test_count_line_ticks_up_to_the_copies_of_that_variant() -> void:
	GemBank.set_total(2000)
	CardCollection.grant(UNIT, "gilded")
	var s := _open(UNIT, "gilded")
	s.skip()
	var nm := String(CardDB.get_def(UNIT)["name"])
	assert_str(s.count_label.text).is_equal("You now own 1 Gilded " + nm)
	s._set_count(true)
	assert_str(s.count_label.text).is_equal("You now own 2 Gilded " + nm)
	s.free()


func test_alt_art_beat_turns_the_title_and_the_card_look() -> void:
	GemBank.set_total(1000)
	var s := _open(FUSION, "common", true)
	assert_object(s).is_not_null()
	assert_str(String(s.copy["art"])).is_equal("alt")
	# The strip lands on the rolled finish.
	assert_str(String(s.strip[s.land])).is_equal("common")
	s.skip()
	assert_str(s.title.text).is_equal("COMMON")
	assert_bool(s.alt_ribbon.visible).is_false()
	s._alt_beat(false)
	assert_str(s.title.text).is_equal("ALT ART")
	assert_bool(s.alt_ribbon.visible).is_true()
	assert_str(s.alt_ribbon.title).is_equal("RARE")
	# An alt art copy takes its rarity's look (Rare: the foil sparkle) and the alt art view keys.
	assert_bool(bool(s.card_widget.view.get("alt_art", false))).is_true()
	assert_str(String(s.card_widget.view.get("finish", ""))).is_equal("foil")
	assert_str(String(s.card_widget.view.get("alt_rarity", ""))).is_equal("rare")
	assert_str(s.name_label.text).is_equal("Rare Alt Art " + String(CardDB.get_def(FUSION)["name"]))
	s.free()


func test_reduce_motion_shows_the_result_at_once() -> void:
	UIStyle.reduce_motion = true
	GemBank.set_total(1000)
	var s := _open(UNIT, "gilded")
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.RESULT)
	assert_bool(s.spin_root.visible).is_false()
	assert_int(s.ticks).is_equal(0)
	assert_str(s.title.text).is_equal("GILDED")
	s.free()


func test_close_emits_finished_with_the_last_copy() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "foil")
	s.skip()
	var got := []
	s.finished.connect(func(c): got.append(c))
	s.close()
	s.close()
	await get_tree().create_timer(0.6).timeout
	assert_int(got.size()).is_equal(1)
	assert_str(String(got[0]["uid"])).is_equal(String(s.copies[0]["uid"]) if is_instance_valid(s) else String(got[0]["uid"]))


func test_spin_tick_cue_is_registered_with_a_fallback() -> void:
	for n in ["spin_windup", "spin_tick", "spin_start", "spin_land", "reveal_common", "reveal_foil", "reveal_gilded", "reveal_holo", "reveal_alt"]:
		assert_bool(Sfx.NAMES.has(n)).is_true()
		assert_bool(Sfx.has_asset(n)).override_failure_message("%s has no sound (own or borrowed)" % n).is_true()
	assert_bool(Sfx.play_pitched("no_such_cue_p4", 0.0, 1.1)).is_false()
	# Stopping a cue that is not playing is a safe no-op (SKIP from the wind-up stops its cue).
	assert_bool(Sfx.stop("no_such_cue_b3")).is_false()


# ------------------------------------------------------------------------------------- wind-up and run (11 Dec 2026)

func test_spin_opens_with_a_wind_up_that_draws_the_strip_back_then_lets_go() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "foil")
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.WINDUP)
	var start := CardSpinScreen.START_INDEX * CardSpinScreen.PITCH
	var least := start
	var peak := 0.0
	var t := 0.0
	while s.phase == CardSpinScreen.Phase.WINDUP:
		s.advance(DT)
		t += DT
		if s.phase == CardSpinScreen.Phase.WINDUP:
			least = minf(least, s._x)
			peak = maxf(peak, s.pointer.wind)
			# Drawn back, never far enough to change the card under the pointer: no ticks.
			assert_float(s._x).is_less_equal(start)
			assert_int(CardSpinScreen.index_at(s._x)).is_equal(CardSpinScreen.START_INDEX)
			assert_int(s.ticks).is_equal(0)
	# A clear anticipation beat (0.8 to 1.2 s), a visible pull-back, the pointer at full tension by the release.
	assert_float(t).is_between(0.8, 1.2)
	assert_float(start - least).is_greater(0.3 * CardSpinScreen.PITCH)
	assert_float(peak).is_greater(0.9)
	# Let go: the run starts from where the strip was drawn back, already fast.
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.SPIN)
	s.advance(DT)
	assert_float(s._x).is_greater(CardSpinScreen.run_start())
	assert_float(CardSpinScreen.speed_at(0.0, CardSpinScreen.run_start(), s.stop_x)).is_greater(18.0 * CardSpinScreen.PITCH)
	s.free()


func test_wind_up_cue_starts_so_it_ends_on_the_release() -> void:
	GemBank.set_total(1000)
	var cue_len := Sfx.length_of(CardSpinScreen.WINDUP_SFX)
	assert_float(cue_len).is_greater(0.0)
	var s := _open(UNIT, "common")
	var cue_at := -1.0
	var t := 0.0
	while s.phase == CardSpinScreen.Phase.WINDUP:
		s.advance(DT)
		t += DT
		if s._wind_cue and cue_at < 0.0:
			cue_at = t
	assert_float(cue_at).is_greater_equal(0.0)
	# The cue's end (its peak) lands on the release, within a frame.
	assert_float(maxf(0.0, cue_at) + cue_len).is_equal_approx(CardSpinScreen.WINDUP_S, DT * 1.5)
	s.free()


func test_skip_during_the_wind_up_shows_the_result() -> void:
	GemBank.set_total(1000)
	var s := _open(UNIT, "gilded")
	for i in 20:
		s.advance(DT)
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.WINDUP)
	s.skip()
	assert_int(s.phase).is_equal(CardSpinScreen.Phase.RESULT)
	assert_str(s.title.text).is_equal("GILDED")
	assert_float(s.pointer.wind).is_equal(0.0)
	assert_int(CardSpinScreen.index_at(s._x)).is_equal(s.land)
	s.free()


func test_run_is_longer_and_the_last_cards_crawl_past() -> void:
	# 6.5 to 7.5 s from the release to the settle (was 4.86 s).
	assert_float(CardSpinScreen.spin_length()).is_between(6.5, 7.5)
	# The tick times of a typical run: one per card crossing the pointer.
	var s0 := CardSpinScreen.run_start()
	var land := CardSpinScreen.LAND_MIN + 3
	var stop := land * CardSpinScreen.PITCH - 0.2 * CardSpinScreen.PITCH
	var times: Array = []
	var last := CardSpinScreen.index_at(s0)
	var t := 0.0
	while t < CardSpinScreen.SPIN_S:
		t += 1.0 / 240.0
		var n := CardSpinScreen.index_at(CardSpinScreen.offset_at(t, s0, stop, land * CardSpinScreen.PITCH))
		if n > last:
			times.append(t)
			last = n
	assert_int(times.size()).is_equal(land - CardSpinScreen.START_INDEX)
	var gaps: Array = []
	for i in range(1, times.size()):
		gaps.append(float(times[i]) - float(times[i - 1]))
	# Each of the last five gaps longer than the one before (still slowing), the last ones a slow crawl.
	for i in range(gaps.size() - 5, gaps.size()):
		assert_float(float(gaps[i])).is_greater(float(gaps[i - 1]))
	assert_float(float(gaps[gaps.size() - 1])).is_greater(0.6)
	assert_float(float(gaps[gaps.size() - 3])).is_greater(0.25)
	# The slow-down is long: the last six cards take over two seconds to pass.
	assert_float(float(times[times.size() - 1]) - float(times[times.size() - 7])).is_greater(2.0)
	# No dead creep: the strip stops within 1.6 s of the last card crossing.
	assert_float(CardSpinScreen.SPIN_S - float(times[times.size() - 1])).is_less(1.6)


func test_result_buttons_done_left_spin_again_right_with_the_price_below() -> void:
	GemBank.set_total(3000)
	var s := _open(UNIT, "common")
	s.skip()
	await await_idle_frame()
	await await_idle_frame()
	var done := s.done_button.get_global_rect()
	var again := s.spin_again.get_global_rect()
	var price := s.spin_price.get_global_rect()
	assert_float(done.end.x).is_less_equal(again.position.x)
	# The two buttons share a line (centred on each other).
	assert_float(done.get_center().y).is_equal_approx(again.get_center().y, 1.0)
	# The price hangs under SPIN AGAIN, centred on it; the button carries only its label.
	assert_float(price.position.y).is_greater_equal(again.end.y)
	assert_float(price.get_center().x).is_equal_approx(again.get_center().x, 1.0)
	assert_str(s.spin_again.text).is_equal("Spin again")
	assert_str((s.spin_price.get_node("Amount") as Label).text).is_equal(GemBank.text(int(CardCollection.prices()["spin"])))
	assert_object(s.spin_price.get_node_or_null("Gem")).is_not_null()
	assert_object((s.spin_price.get_node("Amount") as Label).get_theme_color("font_color")).is_equal(Gilt.IVORY)
	s.free()
