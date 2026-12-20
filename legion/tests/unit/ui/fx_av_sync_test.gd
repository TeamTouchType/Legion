extends "res://tests/helpers/ui_suite.gd"
## 7 Dec 2026 audit: each effect sound lands on the animation moment it belongs to, and each effect fits the
## time its batch reserves for it. Visual times are measured on the real tweens: _run() steps every gating
## tween of the FxPlayer on a simulated clock (Tween.custom_step), so the tests are deterministic and need
## no real-time waits. Cue times come from FxPlayer's plan or from the pure timing helpers.

## Simulated step (s) and the tolerance of a measured time (a few steps: nested tweens start a step late).
const DT := 1.0 / 480.0
const TOL := 0.02
const SPELL_ID := 41

var _fast := false
var _reduced := false


func before_test() -> void:
	_fast = UIStyle.fast_anim
	_reduced = UIStyle.reduce_motion
	UIStyle.fast_anim = false
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.fast_anim = _fast
	UIStyle.reduce_motion = _reduced


## Steps every gating tween of `fx` by DT until none runs (or `limit` simulated seconds), advancing
## `clock.t` and calling `probe` after each step. Returns the simulated time the last one ended.
func _run(fx: FxPlayer, clock: Dictionary, probe: Callable = Callable(), limit: float = 8.0) -> float:
	var end := 0.0
	while float(clock["t"]) < limit:
		var live: Array = fx._tweens.filter(func(tw): return tw is Tween and tw.is_valid() and tw.is_running())
		if live.is_empty():
			break
		for tw in live:
			(tw as Tween).custom_step(DT)
		clock["t"] = float(clock["t"]) + DT
		end = float(clock["t"])
		if probe.is_valid():
			probe.call()
	return end


func _tag(plan: Array, prefix: String) -> Array:
	return plan.filter(func(s): return String(s["tag"]).begins_with(prefix))


func _unit(p: int, slot: int) -> Dictionary:
	return {"p": p, "zone": "unit", "slot": slot}


# ---------------------------------------------------------------- 1 / 9: Fusion, Arcane, Spirit summons

## Plays the set piece of `kind` into player 0's unit slot 2 and measures it: {slam: when the card lands,
## end: when its last gating tween ends}, in simulated seconds.
func _measure_summon(gs: GameScreen, kind: String) -> Dictionary:
	var w: CardWidget = gs.fx_slot_item(0, "unit", 2)["widget"]
	w.visible = true
	var clock := {"t": 0.0}
	var seen := {"high": false, "slam": -1.0}
	var probe := func() -> void:
		if w.fx_offset.length() > 1.0:
			seen["high"] = true
		elif bool(seen["high"]) and float(seen["slam"]) < 0.0:
			seen["slam"] = float(clock["t"])
	gs.fx.summon.play(kind, 0, 2, [], {"k": "summon", "p": 0, "slot": 2, "id": SPELL_ID}, {})
	var end := _run(gs.fx, clock, probe)
	gs.fx.finish_all()
	return {"slam": float(seen["slam"]), "end": end}


func test_summon_land_time_is_when_the_card_really_slams_down() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	for kind in ["fusion", "arcane", "spirit"]:
		# Act
		var m := _measure_summon(gs, kind)
		# Assert: the slam (its card_slam cue) comes at land_time, fade-in step included
		assert_float(float(m["slam"])).is_equal_approx(FxSummon.land_time(kind) * gs.fx.time_scale(), TOL)


func test_summon_set_pieces_end_within_the_time_they_hold_the_batch() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	for kind in ["fusion", "arcane", "spirit"]:
		# Act
		var m := _measure_summon(gs, kind)
		# Assert: the glow, vignette and blast all end before the rest of the batch plays
		assert_float(float(m["end"])).is_less_equal(FxSummon.length_for(kind) * gs.fx.time_scale() + TOL)
		assert_float(FxSummon.land_time(kind) + FxSummon.SQUASH + FxSummon.STRETCH + FxSummon.glow_fade(kind)).is_less_equal(float(FxSummon.LEN[kind]))
		assert_float(FxSummon.VIGNETTE_IN + float(FxSummon.CLIMAX[kind]) + FxSummon.VIGNETTE_PAST + FxSummon.vignette_out(kind)).is_less_equal(float(FxSummon.LEN[kind]))
		assert_float(float(FxSummon.CLIMAX[kind]) + FxSummon.blast_life(kind)).is_less_equal(float(FxSummon.LEN[kind]))


func test_summon_lengths_and_climaxes_are_unchanged() -> void:
	# The owner keeps the set-piece lengths (7 Dec): only what plays inside them moved.
	assert_dict(FxSummon.LEN).is_equal({"fusion": 2.97, "arcane": 2.97, "spirit": 2.33})
	assert_dict(FxSummon.CLIMAX).is_equal({"fusion": 1.45, "arcane": 1.95, "spirit": 1.4})
	assert_float(FxSerpent.LEN).is_equal(2.15)
	assert_float(FxTransform.LEN).is_equal(2.3)


func test_summon_lands_on_time_when_animations_are_sped_up() -> void:
	# Arrange: fast animations and the catch-up speed of two waiting views
	var gs := game_screen()
	await await_idle_frame()
	UIStyle.fast_anim = true
	gs.fx.speed = FxViewQueue.speed_for(2)
	# Act
	var m := _measure_summon(gs, "arcane")
	# Assert
	assert_float(float(m["slam"])).is_equal_approx(FxSummon.land_time("arcane") * UIStyle.dur(1.0) / FxViewQueue.speed_for(2), TOL)


# ---------------------------------------------------------------- 2: unit attack

func _attack_e() -> Dictionary:
	return {"k": "battle", "from": {"p": 0, "slot": 0}, "to": {"p": 1, "slot": 0}}


func test_attack_impact_constant_is_the_visual_impact() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	var target: CardWidget = gs.fx_slot_item(1, "unit", 0)["widget"]
	var clock := {"t": 0.0}
	var seen := {"hit": -1.0}
	var probe := func() -> void:
		if target.fx_flash > 0.5 and float(seen["hit"]) < 0.0:
			seen["hit"] = float(clock["t"])
	# Act
	gs.fx.cards.attack({"k": "attack", "from": {"p": 0, "slot": 0}, "to": {"p": 1, "slot": 0}})
	_run(gs.fx, clock, probe)
	gs.fx.finish_all()
	# Assert
	assert_float(float(seen["hit"])).is_equal_approx(FxCardEffects.attack_impact_at() * UIStyle.dur(1.0), TOL)


func test_attack_hit_cue_is_on_the_impact_even_in_a_compressed_batch() -> void:
	# Arrange: a batch longer than MAX_BATCH_TIME (compressed), the attack in its middle
	var gs := game_screen()
	await await_idle_frame()
	var ev := [{"k": "ap", "p": 0, "d": 1}]
	for i in 6:
		ev.append({"k": "exhaust", "p": 0})
	ev.append(_attack_e())
	for i in 6:
		ev.append({"k": "exhaust", "p": 0})
	# Act
	gs.fx.play(ev, {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	# Assert
	var atk := _tag(plan, "attack")
	var hit := _tag(plan, "sfx:impact")
	assert_int(atk.size()).is_equal(1)
	assert_int(hit.size()).is_equal(1)
	assert_float(float(plan[-1]["t"])).is_greater(FxPlan.MAX_TIME * 0.9)   # it was compressed
	assert_float(float(hit[0]["t"]) - float(atk[0]["t"])).is_equal_approx(FxCardEffects.attack_impact_at() * UIStyle.dur(1.0), 0.001)


func test_attack_hit_cue_is_at_once_under_reduced_motion() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	UIStyle.reduce_motion = true
	# Act
	gs.fx.play([_attack_e()], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	# Assert: reduced motion lands the hit at once, and the cue with it
	assert_float(float(_tag(plan, "sfx:impact")[0]["t"])).is_equal_approx(float(_tag(plan, "attack")[0]["t"]), 0.001)


# ---------------------------------------------------------------- 3: stat change

func test_stat_cue_plays_when_the_card_glows_not_with_the_arrow() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	var up := {"k": "stat", "at": _unit(0, 0), "from": _unit(1, 1), "atk": 2, "def": 0}
	var down := {"k": "stat", "at": _unit(1, 0), "atk": -1, "def": 0}
	# Act
	gs.fx.play([up, down], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	# Assert
	var glows := _tag(plan, "stat")
	assert_int(glows.size()).is_equal(2)
	assert_float(float(_tag(plan, "sfx:buff")[0]["t"])).is_equal_approx(float(glows[0]["t"]), 0.001)
	assert_float(float(_tag(plan, "sfx:debuff")[0]["t"])).is_equal_approx(float(glows[1]["t"]), 0.001)
	assert_float(float(glows[0]["t"]) - float(_tag(plan, "arrow")[0]["t"])).is_equal_approx(FxCardEffects.STAT_ARROW_LEAD * UIStyle.dur(1.0), 0.001)


# ---------------------------------------------------------------- 4: turn and phase banners

func _banner_cues(gs: GameScreen, ev: Array) -> Array:
	var clock := {"t": 0.0}
	var calls := []
	gs.fx.banner.play_sfx = func(n: String) -> void: calls.append([n, float(clock["t"])])
	gs.fx.play(ev, {})
	var plan: Array = gs.fx.last_plan
	assert_array(_tag(plan, "sfx:phase")).is_empty()   # the banner plays its own cue as it shows
	assert_array(_tag(plan, "sfx:turn")).is_empty()
	_run(gs.fx, clock)
	gs.fx.finish_all()
	return calls


func test_phase_without_a_banner_is_silent() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	# Act: a turn start (its Setup phase shows no banner of its own)
	var calls := _banner_cues(gs, [{"k": "turn", "p": 0, "turn": 3}, {"k": "phase", "phase": "main1", "turn": 3}])
	# Assert
	assert_array(calls.map(func(c): return c[0])).is_equal(["turn"])


func test_phase_cue_plays_with_its_banner_never_with_the_turn_cue() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	# Act: the turn banner and a Battle phase banner in one batch (they show one after the other)
	var calls := _banner_cues(gs, [{"k": "turn", "p": 0, "turn": 3}, {"k": "phase", "phase": "battle", "turn": 3}])
	# Assert
	assert_array(calls.map(func(c): return c[0])).is_equal(["turn", "phase"])
	var banner_len := (0.16 + FxBanner.HOLD + 0.14) * UIStyle.dur(1.0)
	assert_float(float(calls[1][1]) - float(calls[0][1])).is_greater_equal(banner_len - TOL)


func test_phase_banner_alone_plays_its_cue() -> void:
	var gs := game_screen()
	await await_idle_frame()
	var calls := _banner_cues(gs, [{"k": "phase", "phase": "main2", "turn": 3}])
	assert_array(calls.map(func(c): return c[0])).is_equal(["phase"])
	assert_float(float(calls[0][1])).is_less(TOL)


# ---------------------------------------------------------------- 5: Divine Serpents

func test_serpent_destroy_cues_are_far_enough_apart_to_both_play() -> void:
	# At normal speed every card's crack sounds, beyond Sfx's same-name limit plus a frame of jitter.
	var frame := 1.0 / 60.0
	assert_float(FxSerpent.MERGE_STAGGER - frame).is_greater_equal(Sfx.MIN_INTERVAL_MS / 1000.0)
	for i in 3:
		assert_bool(FxSerpent.destroy_cue_plays(i, 1.0)).is_true()
	# Sped up so far that a second crack would be dropped, only the first card's sounds (deliberately).
	assert_bool(FxSerpent.destroy_cue_plays(0, 0.25)).is_true()
	assert_bool(FxSerpent.destroy_cue_plays(1, 0.25)).is_false()


func test_serpent_merge_still_ends_before_the_strike() -> void:
	# The last of three Serpents finishes merging into the coil before the serpent strikes.
	assert_float(FxSerpent.merge_delay(2) + 0.3 + FxSerpent.REAR_AT - FxSerpent.FORM_AT).is_less(FxSerpent.STRIKE_AT)


# ---------------------------------------------------------------- 6: one time scale for sound and sight

func test_time_scale_combines_fast_animations_and_catch_up_speed() -> void:
	var gs := game_screen()
	await await_idle_frame()
	gs.fx.speed = 1.5
	assert_float(gs.fx.time_scale()).is_equal_approx(1.0 / 1.5, 0.0001)
	UIStyle.fast_anim = true
	assert_float(gs.fx.time_scale()).is_equal_approx(0.5 / 1.5, 0.0001)
	gs.fx.speed = 1.0


## The real time the sync point of a cue (`sync_in` s into its file) is heard, for cue_start result `c`.
func _heard(c: Vector2, sync_in: float) -> float:
	return c.x + sync_in - c.y


func test_cue_sync_points_land_on_their_visual_at_every_speed() -> void:
	for scale in [1.0, 0.8, 0.5, 0.4, 0.25]:
		# fusion_vortex: its peak on the climax
		var climax := float(FxSummon.CLIMAX["fusion"])
		var peak := float(FxSummon.CHARGE_PEAK["fusion"])
		var c := FxSummon.charge_cue("fusion", scale)
		assert_float(_heard(c, peak)).is_equal_approx(climax * scale, 0.0001)
		assert_float(c.y).is_greater_equal(0.0)
		# arcane_full / spirit_full: the impact inside the one long cue on the climax
		for kind in ["arcane", "spirit"]:
			var full := FxSummon.full_cue(kind, scale)
			assert_float(_heard(full, float(FxSummon.CLIMAX[kind]))).is_equal_approx(float(FxSummon.CLIMAX[kind]) * scale, 0.0001)
		# spell_cast: its crest on the spotlight card's landing; trap_spring: from its start on the landing
		var spell := FxSpotlight.cue_for(FxSpotlight.SOUND_SPELL, scale)
		assert_float(_heard(spell, float(FxSpotlight.CUE_PEAK["spell_cast"]))).is_equal_approx(FxSpotlight.FLY_IN * scale, 0.0001)
		assert_float(spell.y).is_greater_equal(0.0)
		assert_vector(FxSpotlight.cue_for(FxSpotlight.SOUND_TRAP, scale)).is_equal(Vector2(FxSpotlight.FLY_IN * scale, 0.0))
		# serpent_strike: its strike on STRIKE_AT
		var sc := FxSerpent.strike_cue(scale)
		assert_float(_heard(sc, FxSerpent.STRIKE_CUE_LEAD)).is_equal_approx(FxSerpent.STRIKE_AT * scale, 0.0001)
	# At normal speed nothing is skipped: every cue plays from its start.
	assert_float(FxSummon.full_cue("arcane", 1.0).y).is_equal(0.0)
	assert_float(FxSummon.charge_cue("fusion").x).is_equal_approx(float(FxSummon.CLIMAX["fusion"]) - float(FxSummon.CHARGE_PEAK["fusion"]), 0.0001)


func test_lethal_impact_constant_is_the_visual_impact() -> void:
	# Arrange: a killing direct attack by player 0's unit in slot 0
	var gs := game_screen()
	await await_idle_frame()
	var w: CardWidget = gs.fx_slot_item(0, "unit", 0)["widget"]
	var e := {"k": "attack", "from": {"p": 0, "slot": 0}, "to": {"p": 1, "direct": true}}
	var info := FxStrike.detect([e, {"k": "hp", "p": 1, "d": -9}, {"k": "game_over", "winner": 0}])
	var clock := {"t": 0.0}
	var seen := {"hit": -1.0}
	var probe := func() -> void:
		# The lunge grows the attacker to 1.4x and ends on the impact.
		if w.scale.x >= 1.399 and float(seen["hit"]) < 0.0:
			seen["hit"] = float(clock["t"])
	# Act
	gs.fx.strike.lethal(e, info)
	_run(gs.fx, clock, probe, 3.0)
	gs.fx.finish_all()
	# Assert
	assert_float(FxStrike.lethal_impact_at()).is_equal_approx(1.5, 0.0001)
	assert_float(float(seen["hit"])).is_equal_approx(FxStrike.lethal_impact_at(), TOL)


func test_lethal_charge_crest_lands_on_the_impact() -> void:
	for fast in [false, true]:
		UIStyle.fast_anim = fast
		var c := FxStrike.charge_cue()
		assert_float(_heard(c, FxStrike.CHARGE_PEAK)).is_equal_approx(FxStrike.lethal_impact_at(), 0.0001)
		assert_float(c.y).is_greater_equal(0.0)
	# At normal speed the whole riser plays: it starts after the sequence does, from its first sample.
	UIStyle.fast_anim = false
	assert_float(FxStrike.charge_cue().x).is_greater(0.0)
	assert_float(FxStrike.charge_cue().y).is_equal(0.0)


func test_charge_crests_sit_inside_their_files() -> void:
	# Each crest constant is a moment of its cue, before its let-go ends (sfx-timing-2026-12-07.md).
	var crests := {"fusion_vortex": float(FxSummon.CHARGE_PEAK["fusion"]), "charge": FxStrike.CHARGE_PEAK}
	for n in crests:
		var s: AudioStream = load("res://assets/audio/sfx/%s.wav" % n)
		assert_object(s).is_not_null()
		assert_float(float(crests[n])).is_less(s.get_length())
		assert_float(float(crests[n])).is_greater(s.get_length() * 0.5)


## The real time a card's arrival lands, measured on its tweens: `node` gets its landing glow then.
func _measure_landing(gs: GameScreen, node: CanvasItem, glow_at_land: float) -> float:
	var clock := {"t": 0.0}
	var seen := {"land": -1.0}
	var probe := func() -> void:
		if is_instance_valid(node) and node.fx_glow.a >= glow_at_land - 0.01 and float(seen["land"]) < 0.0:
			seen["land"] = float(clock["t"])
	_run(gs.fx, clock, probe, 2.0)
	gs.fx.finish_all()
	return float(seen["land"])


func test_summon_and_ghost_land_at_the_arrive_time() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	var w: CardWidget = gs.fx_slot_item(0, "unit", 2)["widget"]
	w.visible = true
	# Act / Assert: a summoned card lands (its glow) at ARRIVE_FLY, and so does the B5 ghost
	gs.fx.cards.arrive(0, "unit", 2)
	assert_float(_measure_landing(gs, w, 0.7)).is_equal_approx(FxCardEffects.arrive_land_at() * gs.fx.time_scale(), TOL)
	var g: CardWidget = gs.fx.piles.summon_ghost(0, 2, {"id": SPELL_ID}, true)
	assert_float(_measure_landing(gs, g, 0.8)).is_equal_approx(FxCardEffects.arrive_land_at() * gs.fx.time_scale(), TOL)


## The plan of a lone arrival `e` into player 0's `zone` `slot`: [the arrival's start, its cue's start].
## `arrive_tag` is the arrival's plan tag; `visible` false makes a summon arrive as the B5 ghost.
func _arrival_plan(gs: GameScreen, e: Dictionary, arrive_tag: String, snd: String, visible: bool = true) -> Array:
	var it: Dictionary = gs.fx_slot_item(0, String(e.get("zone", "unit")), int(e["slot"]))
	if not it.is_empty():
		(it["widget"] as CardWidget).visible = visible
	gs.fx.play([e], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	var arrive := _tag(plan, arrive_tag)
	var cue := _tag(plan, "sfx:" + snd)
	assert_int(arrive.size()).is_equal(1)
	assert_int(cue.size()).is_equal(1)
	return [float(arrive[0]["t"]), float(cue[0]["t"])]


func test_arrival_hits_land_on_the_card_landing() -> void:
	# Arrange: a summon (the card, or the B5 ghost of a unit already gone), a card played face up and one set
	var gs := game_screen()
	await await_idle_frame()
	var cases := [
		[{"k": "summon", "p": 0, "slot": 2, "id": SPELL_ID}, "summon:0:2", "summon", true],
		[{"k": "summon", "p": 0, "slot": 2, "id": SPELL_ID}, "summon_ghost:0:2", "summon", false],
		[{"k": "play", "p": 0, "zone": "unit", "slot": 3, "id": SPELL_ID}, "play", "card_play", true],
		[{"k": "play", "p": 0, "zone": "backrow", "slot": 1}, "play", "card_set", true],
	]
	for mode in ["normal", "fast", "reduced"]:
		UIStyle.fast_anim = mode == "fast"
		UIStyle.reduce_motion = mode == "reduced"
		for cs in cases:
			assert_str(Sfx.for_fx(cs[0], 0)).is_equal(String(cs[2]))
			# Act
			var r := _arrival_plan(gs, cs[0], cs[1], cs[2], cs[3])
			var c := FxCardEffects.arrive_cue(String(cs[2]), gs.fx.time_scale())
			# Assert: the hit (ARRIVE_HIT into the file, less what the cue skips) is heard on the landing
			var landing := float(r[0]) + FxCardEffects.arrive_land_at() * gs.fx.time_scale()
			var hit := float(FxCardEffects.ARRIVE_HIT[cs[2]])
			assert_float(_heard(Vector2(float(r[1]), c.y), hit)).override_failure_message(
				"%s (%s): hit heard at %.3f s, landing at %.3f s" % [cs[2], mode, _heard(Vector2(float(r[1]), c.y), hit), landing]).is_equal_approx(landing, 0.001)
	# At normal speed each cue plays whole: it starts after the arrival does, from its first sample.
	UIStyle.fast_anim = false
	UIStyle.reduce_motion = false
	for snd in FxCardEffects.ARRIVE_HIT:
		assert_float(FxCardEffects.arrive_cue(snd, 1.0).x).is_equal_approx(FxCardEffects.ARRIVE_FLY - float(FxCardEffects.ARRIVE_HIT[snd]), 0.0001)
		assert_float(FxCardEffects.arrive_cue(snd, 1.0).y).is_equal(0.0)


## The plan of a lone "play" into player 0's `zone`: {cue tag: its start}, for the sfx cues only.
func _play_sounds(gs: GameScreen, zone: String) -> Dictionary:
	gs.fx.play([{"k": "play", "p": 0, "zone": zone, "slot": 0}], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	var out := {}
	for st in _tag(plan, "sfx:"):
		assert_bool(out.has(String(st["tag"]))).is_false()
		out[String(st["tag"])] = float(st["t"])
	return out


func test_power_play_follows_card_play_once_it_has_finished() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	var cp_len := Sfx.length_of("card_play")
	assert_float(cp_len).is_greater(0.0)
	for mode in ["normal", "fast", "reduced"]:
		UIStyle.fast_anim = mode == "fast"
		UIStyle.reduce_motion = mode == "reduced"
		# Act
		var snd := _play_sounds(gs, "power")
		# Assert: card_play (its hit on the landing), then power_play as soon as what is left of it ends
		assert_array(snd.keys()).contains_exactly_in_any_order(["sfx:card_play", "sfx:" + FxBatchPlanner.POWER_CUE])
		var c := FxCardEffects.arrive_cue("card_play", gs.fx.time_scale())
		assert_float(float(snd["sfx:" + FxBatchPlanner.POWER_CUE]) - float(snd["sfx:card_play"])).is_equal_approx(cp_len - c.y, 0.001)


func test_backrow_set_and_unit_play_get_no_power_flourish() -> void:
	var gs := game_screen()
	await await_idle_frame()
	assert_array(_play_sounds(gs, "backrow").keys()).contains_exactly(["sfx:card_set"])
	assert_array(_play_sounds(gs, "unit").keys()).contains_exactly(["sfx:card_play"])
	assert_bool(Sfx.NAMES.has(FxBatchPlanner.POWER_CUE)).is_true()
	assert_bool(ResourceLoader.exists(Sfx.DIR + FxBatchPlanner.POWER_CUE + ".wav")).is_true()


func test_arrival_hits_sit_inside_their_files() -> void:
	# The owner's summon peak (7 Dec): its deep thump at 0.18 s, not its 0.07 s slap.
	assert_float(float(FxCardEffects.ARRIVE_HIT["summon"])).is_equal_approx(0.18, 0.0001)
	for snd in FxCardEffects.ARRIVE_HIT:
		var s: AudioStream = load("res://assets/audio/sfx/%s.wav" % snd)
		assert_float(float(FxCardEffects.ARRIVE_HIT[snd])).is_less(s.get_length())
		assert_float(float(FxCardEffects.ARRIVE_HIT[snd])).is_less_equal(FxCardEffects.ARRIVE_FLY)


func test_coin_flip_spin_fills_the_spin_and_ends_by_the_landing() -> void:
	# The spin cue plays from the flick; the landing has its own sounds at SPIN_TIME (7 Dec).
	var s: AudioStream = load("res://assets/audio/sfx/coin_flip.wav")
	assert_float(s.get_length()).is_less_equal(CoinFlip.SPIN_TIME)
	assert_float(s.get_length()).is_greater_equal(CoinFlip.SPIN_TIME * 0.95)


# ---------------------------------------------------------------- 7: Spell / Trap spotlight

func test_spotlight_hold_is_its_real_length() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	gs.fx.spotlight.play_sfx = func(_n: String, _db: float, _from: float) -> void: pass
	var clock := {"t": 0.0}
	var seen := {"gone": -1.0}
	var probe := func() -> void:
		if not gs.fx.spotlight.is_active() and float(seen["gone"]) < 0.0:
			seen["gone"] = float(clock["t"])
	# Act
	gs.fx.spotlight.enqueue({"k": "spotlight", "p": 0, "id": SPELL_ID, "how": "cast"})
	_run(gs.fx, clock, probe)
	gs.fx.finish_all()
	# Assert
	assert_float(float(seen["gone"])).is_equal_approx(FxSpotlight.HOLD * UIStyle.dur(1.0), TOL)
	assert_float(FxSpotlight.HOLD).is_equal_approx(FxSpotlight.FLY_IN + FxSpotlight.ARRIVE + 2.0 * FxSpotlight.BREATH + FxSpotlight.EXIT, 0.0001)
	assert_float(FxSpotlight.CALM_FADE * 2.0 + FxSpotlight.CALM_HOLD).is_less_equal(FxSpotlight.HOLD)


# ---------------------------------------------------------------- 8: Hypnotise glide

func test_control_move_length_is_its_real_length() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	var clock := {"t": 0.0}
	# Act
	gs.fx.control.move({"k": "control", "from": _unit(1, 2), "to": _unit(0, 5), "p": 0, "id": 13, "back": false})
	var end := _run(gs.fx, clock)
	gs.fx.finish_all()
	# Assert
	assert_float(end).is_greater(0.0)
	assert_float(end).is_equal_approx(FxControlMove.length_for() * UIStyle.dur(1.0), TOL)


func test_effects_after_a_control_move_wait_for_it() -> void:
	# Owner (7 Dec): the batch holds for the Hypnotise glide, scaled like every hold (and its calm variant).
	var gs := game_screen()
	await await_idle_frame()
	for mode in ["normal", "fast", "reduced"]:
		UIStyle.fast_anim = mode == "fast"
		UIStyle.reduce_motion = mode == "reduced"
		# Act: a control move, then an Exhaust in the same batch
		gs.fx.play([{"k": "control", "from": _unit(1, 2), "to": _unit(0, 5), "p": 0, "id": 13, "back": false},
			{"k": "exhaust", "p": 0}], {})
		var plan: Array = gs.fx.last_plan
		gs.fx.finish_all()
		# Assert
		var mv := _tag(plan, "control")
		var nxt := _tag(plan, "exhaust")
		assert_int(mv.size()).is_equal(1)
		assert_int(nxt.size()).is_equal(1)
		assert_float(float(nxt[0]["t"]) - float(mv[0]["t"])).is_equal_approx(FxControlMove.length_for() * UIStyle.dur(1.0), 0.001)
	assert_float(FxControlMove.length_for()).is_equal_approx(FxControlMove.CALM_IN + FxControlMove.CALM_GLOW, 0.0001)
	UIStyle.reduce_motion = false
	assert_float(FxControlMove.length_for()).is_equal_approx(1.61, 0.0001)
