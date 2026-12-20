extends GdUnitTestSuite
## A seed gives the same draft whatever looks at the series and when: both seats' first offers are drawn when the draft
## starts, seat 0's first, and building a view never draws from the series' random numbers.

const SEED := 12345


func _series(more: Dictionary = {}) -> Series:
	var cfg := {"seed": SEED, "deck_mode": "draft"}
	cfg.merge(more, true)
	var s := Series.new()
	s.setup(cfg)
	return s


func _offers(s: Series) -> Array:
	return [0, 1].map(func(p): return (s.view_for(p)["draft"]["offer"] as Array).map(func(c): return int(c["id"])))


func test_the_seat_whose_view_is_built_first_does_not_change_the_offers() -> void:
	var a := _series()
	a.view_for(0)
	a.view_for(1)
	var b := _series()
	b.view_for(1)
	b.view_for(0)
	assert_array(_offers(b)).is_equal(_offers(a))
	assert_int(b.rng.state).is_equal(a.rng.state)


func test_building_views_draws_nothing() -> void:
	var s := _series()
	var before := s.rng.state
	for p in 2:
		s.view_for(p)
		s.spectator_view(p)
	assert_int(s.rng.state).is_equal(before)


func test_the_offers_of_a_seed_are_those_the_host_always_dealt() -> void:
	# Recorded on release 0.8.26, whose hosts built seat 0's view first.
	assert_array(_offers(_series())).is_equal([[67, 35, 16], [196, 73, 35]])


func test_only_a_drafting_seat_draws_an_offer() -> void:
	var s := _series({"deck_modes": ["starter", "draft"]})
	assert_dict(s.draft[0]).is_empty()
	assert_int((s.draft[1]["offer"] as Array).size()).is_equal(3)
