extends GdUnitTestSuite
## Card upgrades in a match (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): Innate
## puts its cards on top of the Draw pile before the opening hand (deck order kept, never the Extra
## Deck); Economy / Vitality / Empower fire once per game the first time the card is played (a Unit
## summoned, a Spell or Trap resolving, a Power placed), after the card's own effect, with a log line
## and an fx entry; the next game starts with every stamp unused; MatchView.card_view shows
## `upgrades` only where the viewer may see the card's face.

const CHAOS_WITCH := 13
const KRAKESHIN := 70
const RUNE_STONE := 83         # Spell: apply 1 Rune to a unit
const MEDIC_TRAP := 86         # Trap: apply 6 Medic to a unit
const SABOTEURS := 166         # Power, 2 AP
const EXTRA_UNIT := 66         # an Extra Deck unit of starter deck 0


func _filler(n: int) -> Array:
	var deck := []
	for i in n:
		deck.append(TB.FILLER)
	return deck


func _make(ups0: Array = [], deck0: Array = []) -> MatchEngine:
	var m := MatchEngine.new()
	var d0: Array = deck0 if not deck0.is_empty() else _filler(20)
	m.setup([d0, _filler(20)], 0, 7, {"upgrades": [ups0, []]})
	return m


func _upgraded(m: MatchEngine, p: int, id: int, ups: Array, zone: String = "hand") -> int:
	var uid := TB.card(m, p, id, zone)
	m.cards[uid]["upgrades"] = ups.duplicate()
	return uid


func _fx_kinds(m: MatchEngine) -> Array:
	var out := []
	for e in m.log_entries:
		for fx in e["fx"]:
			out.append(fx)
	return out.filter(func(fx): return String(fx.get("k", "")) == "upgrade")


func _summon_from_hand(m: MatchEngine, p: int, uid: int, slot: int) -> void:
	m.players[p]["ap"] = 20
	assert_str(m.submit(p, {"t": "summon", "uid": uid})).is_empty()
	assert_str(TB.choose(m, [TB.slot_label(slot)])).is_empty()
	if TB.pend_kind(m) == "stance":
		TB.choose(m, ["Attack"])


# ---------------------------------------------------------------- setup / Innate

func test_instances_carry_their_deck_copy_upgrades() -> void:
	# Arrange
	var deck := _filler(10)
	deck[2] = CHAOS_WITCH
	var ups := []
	ups.resize(10)
	ups.fill([])
	ups[2] = ["economy"]
	# Act
	var m := _make(ups, deck)
	# Assert
	for uid in m.cards:
		var inst: Dictionary = m.cards[uid]
		assert_bool(inst.has("upgrades") and inst.has("upgrades_used")).is_true()
		if int(inst["owner"]) == 0 and int(inst["id"]) == CHAOS_WITCH:
			assert_array(inst["upgrades"]).is_equal(["economy"])
		else:
			assert_array(inst["upgrades"]).is_empty()


func test_innate_cards_start_on_top_of_draw_in_deck_order() -> void:
	# Arrange: player 1 (who has not drawn yet) has Innate on deck copies 3 and 7.
	var deck := _filler(20)
	deck[3] = CHAOS_WITCH
	deck[7] = KRAKESHIN
	var ups := []
	ups.resize(20)
	ups.fill([])
	ups[3] = ["innate"]
	ups[7] = ["innate"]
	var m := MatchEngine.new()
	# Act
	m.setup([_filler(20), deck], 0, 7, {"upgrades": [[], ups]})
	# Assert: the first Innate copy is the top card (the end of the array), the second right under it.
	var draw: Array = m.players[1]["draw"]
	assert_int(int(m.cards[draw[-1]]["id"])).is_equal(CHAOS_WITCH)
	assert_int(int(m.cards[draw[-2]]["id"])).is_equal(KRAKESHIN)
	assert_array(m.cards[draw[-1]]["upgrades_used"]).is_equal(["innate"])


func test_innate_cards_are_in_the_opening_hand() -> void:
	# Arrange: the first player draws 4 at the start of turn 1.
	var deck := _filler(30)
	deck[25] = CHAOS_WITCH
	var ups := []
	ups.resize(30)
	ups.fill([])
	ups[25] = ["innate"]
	# Act
	var m := _make(ups, deck)
	# Assert
	var ids: Array = m.players[0]["hand"].map(func(u): return int(m.cards[u]["id"]))
	assert_bool(CHAOS_WITCH in ids).is_true()


func test_innate_never_applies_to_an_extra_deck_card() -> void:
	# Arrange
	var deck := _filler(10)
	deck.append(EXTRA_UNIT)
	var ups := []
	ups.resize(11)
	ups.fill([])
	ups[10] = ["innate", "economy"]
	# Act
	var m := _make(ups, deck)
	# Assert
	var extra: Array = m.players[0]["extra"]
	assert_int(extra.size()).is_equal(1)
	assert_array(m.cards[extra[0]]["upgrades"]).is_equal(["economy"])


# ---------------------------------------------------------------- Economy

func test_economy_gains_one_ap_the_first_time_a_unit_is_summoned() -> void:
	# Arrange
	var m := _make()
	var uid := _upgraded(m, 0, TB.WATER, ["economy"])
	# Act: Basic Mage costs 1.
	_summon_from_hand(m, 0, uid, 0)
	# Assert
	assert_int(int(m.players[0]["ap"])).is_equal(20)
	assert_array(m.cards[uid]["upgrades_used"]).is_equal(["economy"])
	assert_str(TB.log_text(m)).contains("Economy")
	var fx := _fx_kinds(m)
	assert_int(fx.size()).is_equal(1)
	assert_str(String(fx[0]["key"])).is_equal("economy")
	assert_int(int(fx[0]["p"])).is_equal(0)


func test_economy_fires_only_once_per_game() -> void:
	# Arrange: summoned once (fires), returned to hand, summoned again.
	var m := _make()
	var uid := _upgraded(m, 0, TB.WATER, ["economy"])
	_summon_from_hand(m, 0, uid, 0)
	m.move_to_pile(uid, "hand")
	# Act
	_summon_from_hand(m, 0, uid, 1)
	# Assert: 20 - 1, no second gain.
	assert_int(int(m.players[0]["ap"])).is_equal(19)
	assert_int(_fx_kinds(m).size()).is_equal(1)


func test_economy_fires_for_a_special_summon_by_an_effect() -> void:
	# Arrange
	var m := _make()
	var uid := _upgraded(m, 0, TB.WATER, ["economy"], "spent")
	m.players[0]["ap"] = 3
	m.push_frame(m.make_frame(-1, 0, [{"op": "summon", "target": uid, "place": "any", "stance": "atk"}], "test summon"))
	m.run()
	if TB.pend_kind(m) != "":
		m.submit(0, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert
	assert_bool(m.unit_on_field(uid)).is_true()
	assert_int(int(m.players[0]["ap"])).is_equal(4)


func test_a_card_without_upgrades_fires_nothing() -> void:
	# Arrange
	var m := _make()
	var uid := TB.card(m, 0, TB.WATER)
	# Act
	_summon_from_hand(m, 0, uid, 0)
	# Assert
	assert_int(int(m.players[0]["ap"])).is_equal(19)
	assert_int(_fx_kinds(m).size()).is_equal(0)


# ---------------------------------------------------------------- Vitality

func test_vitality_heals_ten_after_a_spell_resolves() -> void:
	# Arrange
	var m := _make()
	var target := TB.unit(m, 0, TB.WATER, 0)
	var sp := _upgraded(m, 0, RUNE_STONE, ["vitality"])
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var hp := int(m.players[0]["hp"])
	# Act
	m.players[0]["ap"] = 20
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [target])).is_empty()
	# Assert: healed after the Spell's own Rune.
	assert_int(int(m.players[0]["hp"])).is_equal(hp + CardUpgrades.amount("vitality"))
	assert_int(m.status_count(target, "rune")).is_equal(1)
	var text := TB.log_text(m)
	assert_int(text.find("gains 1 Rune")).is_greater(-1)
	assert_int(text.find("Vitality")).is_greater(text.find("gains 1 Rune"))
	assert_array(m.cards[sp]["upgrades_used"]).is_equal(["vitality"])


func test_vitality_heals_after_a_trap_resolves() -> void:
	# Arrange
	var m := _make()
	var target := TB.unit(m, 0, TB.WATER, 0)
	var tr := TB.set_card(m, 0, MEDIC_TRAP, 0)
	m.cards[tr]["upgrades"] = ["vitality"]
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var hp := int(m.players[0]["hp"])
	# Act
	m.activate_trap(tr, 0, {"name": "destroyed"})
	m.run()
	if TB.pend_kind(m) != "":
		assert_str(TB.choose_uids(m, [target])).is_empty()
	# Assert
	assert_int(m.status_count(target, "medic")).is_equal(6)
	assert_int(int(m.players[0]["hp"])).is_equal(hp + 10)


func test_a_negated_spell_fires_no_upgrade() -> void:
	# Arrange
	var m := _make()
	var target := TB.unit(m, 0, TB.WATER, 0)
	var sp := _upgraded(m, 0, RUNE_STONE, ["vitality"])
	var hp := int(m.players[0]["hp"])
	m.players[0]["ap"] = 20
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	# Act: negate the cast before it resolves (find its frame).
	for f in m.stack:
		if int(f["src"]) == sp:
			f["negated"] = true
	assert_str(TB.choose_uids(m, [target])).is_empty()
	# Assert
	assert_int(int(m.players[0]["hp"])).is_equal(hp)
	assert_array(m.cards[sp]["upgrades_used"]).is_empty()


# ---------------------------------------------------------------- Power placed

func test_vitality_heals_when_a_power_is_placed() -> void:
	# Arrange
	var m := _make()
	var pw := _upgraded(m, 0, SABOTEURS, ["vitality"])
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var hp := int(m.players[0]["hp"])
	m.players[0]["ap"] = 20
	# Act
	assert_str(m.submit(0, {"t": "power", "uid": pw})).is_empty()
	while TB.pend_kind(m) != "" and int(m.pending["player"]) == 0:
		m.submit(0, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert
	assert_str(String(m.cards[pw]["zone"])).is_equal("power")
	assert_int(int(m.players[0]["hp"])).is_equal(hp + 10)


# ---------------------------------------------------------------- Empower

func test_empower_gives_every_unit_you_control_four_atk_permanently() -> void:
	# Arrange
	var m := _make()
	var a := TB.unit(m, 0, TB.WATER, 1)
	var foe := TB.unit(m, 1, TB.WATER, 0)
	var uid := _upgraded(m, 0, TB.WATER, ["empower"])
	var base_a := m.atk_of(a)
	var base_foe := m.atk_of(foe)
	# Act
	_summon_from_hand(m, 0, uid, 0)
	# Assert
	assert_int(m.atk_of(a)).is_equal(base_a + 4)
	assert_int(m.atk_of(uid)).is_equal(m.base_atk(uid) + 4)
	assert_int(m.atk_of(foe)).is_equal(base_foe)
	# Permanent: still there on the next turn.
	TB.to_turn2(m)
	assert_int(m.atk_of(a)).is_equal(base_a + 4)


func test_empower_from_a_spell_buffs_the_units_on_the_field() -> void:
	# Arrange
	var m := _make()
	var a := TB.unit(m, 0, TB.WATER, 0)
	var sp := _upgraded(m, 0, RUNE_STONE, ["empower"])
	var base_a := m.atk_of(a)
	m.players[0]["ap"] = 20
	# Act
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_empty()
	assert_str(TB.choose_uids(m, [a])).is_empty()
	# Assert
	assert_int(m.atk_of(a)).is_equal(base_a + 4)


func test_several_upgrades_on_one_copy_all_fire_once() -> void:
	# Arrange
	var m := _make()
	var uid := _upgraded(m, 0, TB.WATER, ["economy", "vitality", "empower"])
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var hp := int(m.players[0]["hp"])
	# Act
	_summon_from_hand(m, 0, uid, 0)
	# Assert
	assert_int(int(m.players[0]["ap"])).is_equal(20)
	assert_int(int(m.players[0]["hp"])).is_equal(hp + 10)
	assert_int(m.atk_of(uid)).is_equal(m.base_atk(uid) + 4)
	assert_int(_fx_kinds(m).size()).is_equal(3)


# ---------------------------------------------------------------- next game

func test_next_game_starts_with_every_stamp_unused() -> void:
	# Arrange: game 1 with an Economy copy that fires.
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 3})
	s.submit(0, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.deck_upgrades[0][4] = ["economy"]      # set before game 2 is built
	s.submit(s.game.active, {"t": "concede"})
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	s.submit(s.last_loser, {"t": "first_player", "who": 0})
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	var m2 := s.game
	var uid := -1
	for u in m2.cards:
		if int(m2.cards[u]["owner"]) == 0 and m2.cards[u]["upgrades"] == ["economy"]:
			uid = u
	# Act: it fires in game 2.
	m2.fire_play_upgrades(uid, 0)
	var used_g2: Array = m2.cards[uid]["upgrades_used"].duplicate()
	s.submit(1 - s.last_loser, {"t": "concede"})   # game 1's winner concedes: 1-1
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	s.submit(s.last_loser, {"t": "first_player", "who": 0})
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	# Assert: game 3's copy is unused again.
	assert_array(used_g2).is_equal(["economy"])
	var m3 := s.game
	assert_object(m3).is_not_same(m2)
	for u in m3.cards:
		if m3.cards[u]["upgrades"] == ["economy"]:
			assert_array(m3.cards[u]["upgrades_used"]).is_empty()


# ---------------------------------------------------------------- views

func test_card_view_shows_upgrades_to_the_owner_of_a_hand_card_only() -> void:
	# Arrange
	var m := _make()
	var uid := _upgraded(m, 0, CHAOS_WITCH, ["economy"])
	# Act
	var own := MatchView.card_view(m, uid, 0)
	var opp := MatchView.card_view(m, uid, 1)
	# Assert
	assert_array(own["upgrades"]).is_equal([{"key": "economy", "used": false}])
	assert_bool(opp.has("upgrades")).is_false()
	assert_bool(bool(opp.get("hidden", false))).is_true()


func test_card_view_shows_used_state_on_the_field_to_both_players() -> void:
	# Arrange
	var m := _make()
	var uid := _upgraded(m, 0, TB.WATER, ["economy", "vitality"])
	_summon_from_hand(m, 0, uid, 0)
	m.cards[uid]["upgrades_used"] = ["economy"]
	# Act
	var v1 := MatchView.card_view(m, uid, 1)
	var spec := MatchView.card_view(m, uid, -1)
	# Assert
	assert_array(v1["upgrades"]).is_equal([{"key": "economy", "used": true}, {"key": "vitality", "used": false}])
	assert_array(spec["upgrades"]).is_equal(v1["upgrades"])


func test_hidden_cards_never_leak_upgrades_in_the_opponent_view() -> void:
	# Arrange: upgraded cards in player 0's hand, Draw and face-down Backrow.
	var m := _make()
	_upgraded(m, 0, CHAOS_WITCH, ["economy"])
	_upgraded(m, 0, KRAKESHIN, ["empower"], "draw")
	var st := TB.set_card(m, 0, MEDIC_TRAP, 1)
	m.cards[st]["upgrades"] = ["vitality"]
	# Act
	var opp_view := JSON.stringify(MatchView.build(m, 1))
	var spec_view := JSON.stringify(MatchView.build_spectator(m, 0, -1))
	var own_view := JSON.stringify(MatchView.build(m, 0))
	# Assert
	for key in ["\"economy\"", "\"empower\"", "\"vitality\""]:
		assert_bool(opp_view.contains(key)).is_false()
		assert_bool(spec_view.contains(key)).is_false()
		assert_bool(own_view.contains(key)).is_true()


func test_card_view_of_a_card_without_upgrades_has_an_empty_list() -> void:
	# Arrange
	var m := _make()
	var uid := TB.card(m, 0, CHAOS_WITCH)
	# Act / Assert
	assert_array(MatchView.card_view(m, uid, 0)["upgrades"]).is_empty()
