extends GdUnitTestSuite
## The owner's upgrade CSV of 11 Dec 2026 (design/data/upgrades-2026-12-11.csv; design/owner-feedback-2026-12-11.md
## #31), in a match: each new upgrade fires once per game ("First time ..."), marks itself used (its seal dims), and
## does what its Effect says. Empower now lasts for the rest of the duel ("permanently gain", the 3 Dec 2026 rule).
## Decisions (the ledger's Decisions log): Tag Team is the player's pick from the Draw pile of a card of the same
## category (a Unit takes any Unit card); Supplies discards the player's pick; Elemental counts as any Type for a
## Fusion's material check and is spent by the first Fusion it is a material of; Cursed Idol's 6 Poison is optional
## with a target choice; Dead Mans Switch fires only when the Unit is destroyed by an attack on it and destroys the
## attacker; Magic Shield saves the card the first time it would be destroyed (not by its own effect); Dimension
## Traveller sends the card to the bottom of Spent instead of Exhaust; Gold Stash adds 25 campaign Gold; Replay
## resolves the activated effect once more (never an Ongoing one).

const RUNE_STONE := 83         # Spell: apply 1 Rune to a unit
const MEDIC_TRAP := 86         # Trap: when your card is destroyed by the opponent, apply 6 Medic to a unit
const SABOTEURS := 166         # Power
const COLUMN_POISON := 76      # On Summon: you can apply 7 Poison to a unit in this column
const OWLBEAR := 189           # Fusion: a Beast Unit + a Physical Unit
const BEAST := 4               # Basic Beast (Water)
const PHYSICAL_DRAGON := 116   # Basic Dragon (Physical)
const SEPPUKU := 68            # ability: Fusion Summon (Field), then destroy this unit
const FIRE_DECK := [110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110, 110]


func _upgraded(m: MatchEngine, p: int, id: int, ups: Array, zone: String = "hand") -> int:
	var uid := TB.card(m, p, id, zone)
	m.cards[uid]["upgrades"] = ups.duplicate()
	return uid


func _field(m: MatchEngine, p: int, id: int, slot: int, ups: Array, stance: String = "atk", atk = null, def = null) -> int:
	var uid := TB.unit(m, p, id, slot, stance, atk, def)
	m.cards[uid]["upgrades"] = ups.duplicate()
	return uid


func _summon(m: MatchEngine, p: int, uid: int, slot: int) -> void:
	m.players[p]["ap"] = 20
	assert_str(m.submit(p, {"t": "summon", "uid": uid})).is_empty()
	assert_str(TB.choose(m, [TB.slot_label(slot)])).is_empty()
	if TB.pend_kind(m) == "stance":
		TB.choose(m, ["Attack"])


func _used(m: MatchEngine, uid: int, key: String) -> bool:
	return key in m.cards[uid]["upgrades_used"]


func _upgrade_fx(m: MatchEngine, key: String) -> int:
	var n := 0
	for e in m.log_entries:
		for fx in e["fx"]:
			if String(fx.get("k", "")) == "upgrade" and String(fx.get("key", "")) == key:
				n += 1
	return n


func _pending_uids(m: MatchEngine) -> Array:
	return (m.pending.get("options", []) as Array).map(func(o): return int(o.get("uid", -1))).filter(func(u): return u != -1)


# ---------------------------------------------------------------- Empower (wording changed: "permanently")

func test_empower_lasts_for_the_rest_of_the_duel_even_off_the_field() -> void:
	# Arrange
	var m := TB.make()
	var a := TB.unit(m, 0, TB.WATER, 1)
	var uid := _upgraded(m, 0, TB.WATER, ["empower"])
	var base := m.base_atk(a)
	_summon(m, 0, uid, 0)
	assert_int(m.atk_of(a)).is_equal(base + 4)
	# Act: the buffed unit leaves the Field and comes back.
	m.move_to_pile(a, "hand")
	m.place_unit(a, 0, 1, "atk")
	# Assert: "permanently gain +4 ATK" is the duel-long kind (the 3 Dec 2026 rule), kept off the Field.
	assert_int(m.atk_of(a)).is_equal(base + 4)


# ---------------------------------------------------------------- Tag Team

func test_tag_team_on_a_unit_offers_only_unit_cards_from_draw_once() -> void:
	# Arrange: the Draw pile holds Units and a Spell.
	var m := TB.make()
	var spell := TB.card(m, 0, RUNE_STONE, "draw")
	var uid := _upgraded(m, 0, TB.FIRE, ["tag_team"])
	var hand_before: int = m.players[0]["hand"].size()
	# Act
	_summon(m, 0, uid, 0)
	# Assert: the player picks from the Draw pile; only Unit cards are offered.
	assert_str(TB.pend_kind(m)).is_equal("select")
	var offered := _pending_uids(m)
	assert_bool(offered.is_empty()).is_false()
	assert_bool(spell in offered).is_false()
	for u in offered:
		assert_str(String(m.cards[u]["zone"])).is_equal("draw")
		assert_bool(m.is_unit(u)).is_true()
	var pick: int = offered[0]
	assert_str(TB.choose_uids(m, [pick])).is_empty()
	assert_str(String(m.cards[pick]["zone"])).is_equal("hand")
	assert_int(m.players[0]["hand"].size()).is_equal(hand_before)   # the summoned card left, the pick came in
	assert_bool(_used(m, uid, "tag_team")).is_true()
	assert_int(_upgrade_fx(m, "tag_team")).is_equal(1)


func test_tag_team_on_a_spell_takes_a_spell_and_fires_once_per_game() -> void:
	# Arrange
	var m := TB.make()
	var a := TB.unit(m, 0, TB.WATER, 0)
	var in_draw := TB.card(m, 0, RUNE_STONE, "draw")
	var sp := _upgraded(m, 0, RUNE_STONE, ["tag_team"])
	m.players[0]["ap"] = 20
	# Act
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	# Assert
	assert_array(_pending_uids(m)).is_equal([in_draw])
	assert_str(TB.choose_uids(m, [in_draw])).is_empty()
	assert_str(String(m.cards[in_draw]["zone"])).is_equal("hand")
	# Played again this game (back in Hand): no second search.
	m.move_to_pile(sp, "hand")
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(_upgrade_fx(m, "tag_team")).is_equal(1)


# ---------------------------------------------------------------- Supplies

func test_supplies_draws_two_then_the_player_discards_one_once() -> void:
	# Arrange
	var m := TB.make()
	var uid := _upgraded(m, 0, TB.FIRE, ["supplies"])
	var hand_before: int = m.players[0]["hand"].size()
	var spent_before: int = m.players[0]["spent"].size()
	# Act
	_summon(m, 0, uid, 0)
	# Assert: two drawn (the summoned card left), then a discard of the player's choice from Hand.
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_int(m.players[0]["hand"].size()).is_equal(hand_before - 1 + 2)
	var offered := _pending_uids(m)
	assert_int(offered.size()).is_equal(m.players[0]["hand"].size())
	var pick: int = offered[-1]
	assert_str(TB.choose_uids(m, [pick])).is_empty()
	assert_str(String(m.cards[pick]["zone"])).is_equal("spent")
	assert_int(m.players[0]["hand"].size()).is_equal(hand_before)
	assert_int(m.players[0]["spent"].size()).is_equal(spent_before + 1)
	assert_bool(_used(m, uid, "supplies")).is_true()


# ---------------------------------------------------------------- Gold Stash

func test_gold_stash_records_25_gold_once() -> void:
	# Arrange
	var m := TB.make()
	var uid := _upgraded(m, 0, TB.FIRE, ["gold_stash"])
	# Act
	_summon(m, 0, uid, 0)
	m.fire_play_upgrades(uid, 0)              # a second play this game gains nothing
	# Assert
	assert_int(int(m.players[0].get("gold_gain", 0))).is_equal(25)
	assert_int(int(m.players[1].get("gold_gain", 0))).is_equal(0)
	assert_bool(_used(m, uid, "gold_stash")).is_true()
	assert_bool(TB.log_text(m).contains("gains 25 Gold")).is_true()


func test_gold_stash_pays_the_campaign_its_gold_after_a_won_fight() -> void:
	# Arrange: a campaign fight with 100 gold, earning 50 for the win.
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1, "names": ["Ana", "Bot"], "mode": "campaign", "deck_mode": "starter",
		"campaign_room": {"kind": "combat", "hp": 60, "max_hp": 60, "gold": 100, "earn": 50,
			"decks": [FIRE_DECK.duplicate(), FIRE_DECK.duplicate()], "upgrades": [[], []], "deck_name": "Mine", "enemy_name": "Bot"}})
	var m := s.game
	var uid := -1
	for u in m.cards:
		if int(m.cards[u]["owner"]) == 0:
			uid = u
			break
	m.cards[uid]["upgrades"] = ["gold_stash"]
	# Act: it fires, then the enemy concedes.
	m.fire_play_upgrades(uid, 0)
	assert_str(s.submit(1, {"t": "concede"})).is_empty()
	# Assert
	assert_int(s.campaign_gold).is_equal(100 + 50 + 25)


# ---------------------------------------------------------------- Elemental

func _fusion_board(elemental: bool) -> Dictionary:
	var m := TB.make()
	m.players[0]["ap"] = 5
	var wyrm := TB.card(m, 0, OWLBEAR, "extra")
	var sp := TB.unit(m, 0, SEPPUKU, 0)
	var b := TB.unit(m, 0, BEAST, 1)
	var w := _field(m, 0, TB.WATER, 2, ["elemental"] if elemental else [])   # a Water Mage: no Physical Unit
	return {"m": m, "wyrm": wyrm, "sp": sp, "b": b, "w": w}


func test_elemental_counts_as_any_type_for_a_fusion_and_is_then_spent() -> void:
	# Arrange
	var plain := _fusion_board(false)
	var d := _fusion_board(true)
	var m: MatchEngine = d["m"]
	# Assert: without Elemental no Physical material, so no Fusion; with it the Water Mage counts as Physical.
	assert_bool(d["wyrm"] in (plain["m"] as MatchEngine).fusion_candidates(0, ["field"])).is_false()
	assert_bool(d["wyrm"] in m.fusion_candidates(0, ["field"])).is_true()
	# Act: Fusion Summon through Seppuku's ability, the Beast and the Elemental Water Mage as materials.
	assert_str(m.submit(0, {"t": "ability", "uid": d["sp"], "idx": 0})).is_empty()
	for v in [d["wyrm"], d["b"], d["w"], 1, 0]:
		assert_bool(m.pending.is_empty()).override_failure_message("waiting for %s" % v).is_false()
		assert_str(m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "values": [v]})).is_empty()
	# Assert
	assert_bool(m.unit_on_field(d["wyrm"])).is_true()
	assert_bool(_used(m, d["w"], "elemental")).is_true()
	assert_int(_upgrade_fx(m, "elemental")).is_equal(1)
	# Spent: it no longer counts as any Type.
	var stats := {"type": m.unit_type(d["w"])}
	assert_bool(m._req_ok(d["w"], {"type": "Physical"}, [])).is_false()
	assert_str(String(stats["type"])).is_equal("Water")


func test_elemental_matches_a_same_type_requirement() -> void:
	# Arrange: a Fire unit and an Elemental Water unit.
	var m := TB.make()
	var f := TB.unit(m, 0, TB.FIRE, 0)
	var w := _field(m, 0, TB.WATER, 1, ["elemental"])
	var plain := TB.unit(m, 0, TB.WATER, 2)
	# Assert
	assert_bool(m._req_ok(w, {"same_type_as": 0}, [f])).is_true()
	assert_bool(m._req_ok(f, {"same_type_as": 0}, [w])).is_true()
	assert_bool(m._req_ok(plain, {"same_type_as": 0}, [f])).is_false()


# ---------------------------------------------------------------- Cursed Idol

func test_cursed_idol_lets_the_player_apply_6_poison_when_tributed() -> void:
	# Arrange: the Elemental-free Fusion board with a Physical Dragon carrying Cursed Idol, and an enemy unit.
	var m := TB.make()
	m.players[0]["ap"] = 5
	var wyrm := TB.card(m, 0, OWLBEAR, "extra")
	var sp := TB.unit(m, 0, SEPPUKU, 0)
	var b := TB.unit(m, 0, BEAST, 1)
	var dr := _field(m, 0, PHYSICAL_DRAGON, 2, ["cursed_idol"])
	var foe := TB.unit(m, 1, TB.WATER, 0)
	# Act
	assert_str(m.submit(0, {"t": "ability", "uid": sp, "idx": 0})).is_empty()
	for v in [wyrm, b, dr, 1, 0]:
		assert_str(m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "values": [v]})).is_empty()
	# Assert: the optional choice (Skip offered), then 6 Poison on the chosen unit.
	assert_str(String(m.pending.get("prompt", ""))).contains("6 Poison")
	assert_bool((m.pending["options"] as Array).any(func(o): return String(o["label"]) == "Skip")).is_true()
	assert_str(TB.choose_uids(m, [foe])).is_empty()
	assert_int(m.status_count(foe, "poison")).is_equal(6)
	assert_bool(_used(m, dr, "cursed_idol")).is_true()


func test_cursed_idol_can_be_skipped_and_is_spent_anyway() -> void:
	# Arrange
	var m := TB.make()
	m.players[0]["ap"] = 5
	var wyrm := TB.card(m, 0, OWLBEAR, "extra")
	var sp := TB.unit(m, 0, SEPPUKU, 0)
	var b := TB.unit(m, 0, BEAST, 1)
	var dr := _field(m, 0, PHYSICAL_DRAGON, 2, ["cursed_idol"])
	var foe := TB.unit(m, 1, TB.WATER, 0)
	assert_str(m.submit(0, {"t": "ability", "uid": sp, "idx": 0})).is_empty()
	for v in [wyrm, b, dr, 1, 0]:
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "values": [v]})
	# Act
	assert_str(TB.choose(m, ["Skip"])).is_empty()
	# Assert
	assert_int(m.status_count(foe, "poison")).is_equal(0)
	assert_bool(_used(m, dr, "cursed_idol")).is_true()


func test_cursed_idol_does_not_fire_on_a_sacrifice() -> void:
	# Arrange
	var m := TB.make()
	var u := _field(m, 0, TB.WATER, 0, ["cursed_idol"])
	# Act: a Sacrifice is not a Tribute.
	m.emit("tribute_or_sacrifice", {"self": u, "ctl": 0, "player": 0, "debilitated": false})
	m.run()
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_bool(_used(m, u, "cursed_idol")).is_false()


# ---------------------------------------------------------------- Dead Mans Switch

func test_dead_mans_switch_destroys_the_attacker_once() -> void:
	# Arrange: player 1 attacks player 0's Defense-stance unit with the switch.
	var m := TB.make()
	var victim := _field(m, 0, TB.WATER, 0, ["dead_mans_switch"], "def", null, 2)
	var attacker := TB.unit(m, 1, TB.FIRE, 0, "atk", 30)
	TB.p1_battle(m)
	# Act
	assert_str(TB.attack(m, attacker, victim)).is_empty()
	# Assert
	assert_bool(m.unit_on_field(victim)).is_false()
	assert_bool(m.unit_on_field(attacker)).is_false()
	assert_bool(_used(m, victim, "dead_mans_switch")).is_true()
	assert_int(_upgrade_fx(m, "dead_mans_switch")).is_equal(1)


func test_dead_mans_switch_waits_when_destroyed_by_an_effect() -> void:
	# Arrange
	var m := TB.make()
	var victim := _field(m, 0, TB.WATER, 0, ["dead_mans_switch"])
	var other := TB.unit(m, 1, TB.FIRE, 0)
	# Act
	TB.kill(m, victim)
	# Assert: not an attack: nothing destroyed, the switch unused.
	assert_bool(m.unit_on_field(other)).is_true()
	assert_bool(_used(m, victim, "dead_mans_switch")).is_false()


# ---------------------------------------------------------------- Magic Shield

func test_magic_shield_saves_a_unit_the_first_time_only() -> void:
	# Arrange
	var m := TB.make()
	var u := _field(m, 0, TB.WATER, 0, ["magic_shield"])
	# Act / Assert
	TB.kill(m, u)
	assert_bool(m.unit_on_field(u)).is_true()
	assert_bool(_used(m, u, "magic_shield")).is_true()
	assert_bool(TB.log_text(m).contains("is not destroyed (Magic Shield)")).is_true()
	TB.kill(m, u)
	assert_bool(m.unit_on_field(u)).is_false()


func test_magic_shield_saves_a_unit_in_battle() -> void:
	# Arrange
	var m := TB.make()
	var victim := _field(m, 0, TB.WATER, 0, ["magic_shield"], "def", null, 2)
	var attacker := TB.unit(m, 1, TB.FIRE, 0, "atk", 30)
	TB.p1_battle(m)
	# Act
	assert_str(TB.attack(m, attacker, victim)).is_empty()
	# Assert
	assert_bool(m.unit_on_field(victim)).is_true()
	assert_bool(_used(m, victim, "magic_shield")).is_true()


func test_magic_shield_saves_a_set_trap() -> void:
	# Arrange
	var m := TB.make()
	var t := TB.set_card(m, 0, MEDIC_TRAP, 0)
	m.cards[t]["upgrades"] = ["magic_shield"]
	# Act
	TB.kill(m, t)
	# Assert: the set card stays (and its name stays private).
	assert_str(String(m.cards[t]["zone"])).is_equal("backrow")
	assert_bool(_used(m, t, "magic_shield")).is_true()
	assert_bool(TB.log_text(m).contains(m.name_of(t))).is_false()


func test_magic_shield_is_not_spent_while_shield_status_saves_it() -> void:
	# Arrange
	var m := TB.make()
	var u := _field(m, 0, TB.WATER, 0, ["magic_shield"])
	m.apply_status(u, "eternal", 1)
	# Act
	TB.kill(m, u)
	# Assert
	assert_bool(m.unit_on_field(u)).is_true()
	assert_bool(_used(m, u, "magic_shield")).is_false()


# ---------------------------------------------------------------- Dimension Traveller

func test_dimension_traveller_goes_to_the_bottom_of_spent_the_first_time() -> void:
	# Arrange
	var m := TB.make()
	var old_spent := TB.card(m, 0, TB.WATER, "spent")
	var u := _field(m, 0, TB.FIRE, 0, ["dimension_traveller"])
	# Act
	m._leave_field(u, "exhaust", "effect")
	# Assert: Spent, under the card already there; then Exhausted for real the next time.
	assert_str(String(m.cards[u]["zone"])).is_equal("spent")
	assert_int(int(m.players[0]["spent"][0])).is_equal(u)
	assert_int(int(m.players[0]["spent"][-1])).is_equal(old_spent)
	assert_bool(_used(m, u, "dimension_traveller")).is_true()
	m.move_to_pile(u, "exhaust")
	assert_str(String(m.cards[u]["zone"])).is_equal("exhaust")


func test_dimension_traveller_from_a_hidden_pile_names_the_card_to_its_owner_only() -> void:
	# Arrange
	var m := TB.make()
	var u := _upgraded(m, 0, RUNE_STONE, ["dimension_traveller"])
	# Act
	m.move_to_pile(u, "exhaust")
	# Assert
	assert_str(String(m.cards[u]["zone"])).is_equal("spent")
	var e: Dictionary = m.log_entries[-1]
	assert_str(String(e["pub"])).is_equal("A card's Dimension Traveller upgrade fires.")
	assert_str(String(e["priv"][0])).contains(m.name_of(u))


# ---------------------------------------------------------------- Replay

func test_replay_resolves_a_spell_effect_twice_the_first_time() -> void:
	# Arrange
	var m := TB.make()
	var a := TB.unit(m, 0, TB.WATER, 0)
	var sp := _upgraded(m, 0, RUNE_STONE, ["replay"])
	m.players[0]["ap"] = 20
	# Act
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	# Assert: the effect is replayed (its target asked again), then the Spell goes to Spent.
	assert_bool(_used(m, sp, "replay")).is_true()
	assert_bool(a in _pending_uids(m)).is_true()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	assert_int(m.status_count(a, "rune")).is_equal(2)
	assert_str(String(m.cards[sp]["zone"])).is_equal("spent")
	assert_int(_upgrade_fx(m, "replay")).is_equal(1)
	# Only the first time: cast again, one Rune.
	m.move_to_pile(sp, "hand")
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(m.status_count(a, "rune")).is_equal(3)


func test_replay_repeats_an_on_summon_effect_and_waits_when_declined() -> void:
	# Arrange: an On Summon "you can apply 7 Poison to a unit in this column".
	var m := TB.make()
	var foe := TB.unit(m, 1, TB.WATER, 0)
	var declined := _upgraded(m, 0, COLUMN_POISON, ["replay"])
	_summon(m, 0, declined, 0)
	# Act 1: decline the optional effect: it was not activated, so Replay waits.
	assert_str(TB.choose(m, ["Skip"])).is_empty()
	assert_bool(_used(m, declined, "replay")).is_false()
	# Act 2: another copy (behind the first, the same column) used: the effect resolves twice.
	var used := _upgraded(m, 0, COLUMN_POISON, ["replay"])
	_summon(m, 0, used, 3)
	assert_bool(foe in _pending_uids(m)).is_true()
	assert_str(TB.choose_uids(m, [foe])).is_empty()
	# Assert
	assert_bool(_used(m, used, "replay")).is_true()
	assert_bool(foe in _pending_uids(m)).is_true()
	assert_str(TB.choose_uids(m, [foe])).is_empty()
	assert_int(m.status_count(foe, "poison")).is_equal(14)


func test_replay_never_fires_for_a_card_with_no_activated_effect() -> void:
	# Arrange: a Power has no activated effect here: placing it is not an effect activation.
	var m := TB.make()
	var pw := _upgraded(m, 0, SABOTEURS, ["replay"])
	m.players[0]["ap"] = 20
	# Act
	assert_str(m.submit(0, {"t": "power", "uid": pw})).is_empty()
	TB.choose(m, ["column 1"])
	# Assert
	assert_bool(_used(m, pw, "replay")).is_false()
