extends GdUnitTestSuite
## Owner feedback of 3 Dec 2026, batch 2 (design/owner-feedback-2026-12-03.md), rules side:
## FB-9  Void Basilisk (67) may be one of its own Fusion materials; it ends Exhausted either way.
## FB-14 No Unit or Power effect is activated, and no Spell or Power is played, in the Battle Phase;
##       Traps still respond and triggered effects still resolve there.

const VOID_BASILISK := 67            # Dragon / Dark; Once Per Turn: Fusion Summon (Field and/or Spent)
const MONSTER_DARK := 129            # Basic Monster (Dark)
const MIRRORFLESH := 94              # Fusion: a unit with a Type + a unit of the same Type
const DANTE := 36                    # Fusion with an ability: Apply 1 Cleanse or 8 Burn to a unit
const ARCANE_SANCT := 91             # Power (a start-of-turn Rune again since 2026-12-07c)
const PRESERVATION_JAR := 92         # Power; ability: apply 1 Retain to a card in your Hand
const TYRANTS_LANTERN := 179         # Spell
const AMBUSH_SPELL := 82             # Fusion Configuration (Spell), used as a set Spell
const MAGIC_CYLINDER := 45           # Trap: answers an attack
const EDWIN := 16                    # gains 1 Rune when you destroy an opponent's unit (a trigger)
const MAGE_WATER := 1                # Basic Mage (Water) 8/8


func _slots(m: MatchEngine) -> Array:
	return m.pending.get("options", []).map(func(o): return int(o.get("slot", -1)))


# ---------------------------------------------------------------- FB-9 Void Basilisk

# @cards 67,94
func test_fb9_void_basilisk_tributes_itself_then_ends_exhausted() -> void:
	# Arrange
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)                 # Dark
	var mon := TB.unit(m, 0, MONSTER_DARK, 1)                 # the only other Dark unit
	var mf := TB.card(m, 0, MIRRORFLESH, "extra")
	# Act
	assert_str(TB.ability(m, vb)).is_empty()
	TB.choose_uids(m, [mf])
	var offered: Array = m.pending.get("options", []).map(func(o): return int(o["v"]))
	assert_bool(vb in offered).override_failure_message(str(offered)).is_true()
	TB.choose_uids(m, [vb])
	TB.choose_uids(m, [mon])
	assert_bool(0 in _slots(m)).is_true()                     # its own zone takes the Fusion unit
	TB.choose(m, ["Front row, column 1"])
	TB.choose(m, ["Attack"])
	# Assert: Tributed from the Field (to Spent like any material), then exhausted after the summon.
	assert_str(CF.zone(m, mf)).is_equal("unit")
	assert_str(CF.zone(m, vb)).is_equal("exhaust")
	assert_str(CF.zone(m, mon)).is_equal("spent")
	var i_trib := TB.log_index(m, "tributes Void Basilisk")
	var i_sum := TB.log_index(m, "summons Mirrorflesh")
	var i_exh := TB.log_index(m, "moves a card from Spent to Exhaust")   # Spent is hidden: the public line
	assert_bool(i_trib >= 0 and i_trib < i_exh and i_sum < i_exh).override_failure_message("tribute %d summon %d exhaust %d" % [i_trib, i_sum, i_exh]).is_true()


# @cards 67,94
func test_fb9_void_basilisk_with_a_spent_material_exhausts_both() -> void:
	# Arrange: Basilisk on the Field and a Dark unit in Spent.
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)
	var mon := TB.card(m, 0, MONSTER_DARK, "spent")
	var mf := TB.card(m, 0, MIRRORFLESH, "extra")
	# Act
	assert_str(TB.ability(m, vb)).is_empty()
	TB.choose_uids(m, [mf])
	TB.choose_uids(m, [vb])
	TB.choose_uids(m, [mon])
	TB.choose(m, ["Front row, column 1"])
	TB.choose(m, ["Attack"])
	# Assert
	assert_str(CF.zone(m, mf)).is_equal("unit")
	assert_str(CF.zone(m, vb)).is_equal("exhaust")
	assert_str(CF.zone(m, mon)).is_equal("exhaust")


# @cards 67,94
func test_fb9_void_basilisk_on_a_full_board_can_fuse_with_itself() -> void:
	# Arrange: no free zone; Basilisk + the Monster are the only Dark pair.
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)
	TB.unit(m, 0, MONSTER_DARK, 1)
	for s in range(2, 6):
		TB.unit(m, 0, 111, s)                                 # Basic Dragon (Fire)
	TB.card(m, 0, MIRRORFLESH, "extra")
	# Act / Assert
	assert_str(m.validate(0, {"t": "ability", "uid": vb, "idx": 0})).is_equal("")


# ---------------------------------------------------------------- FB-14 Battle Phase

# @cards 36
func test_fb14_unit_ability_refused_in_battle_allowed_in_setup() -> void:
	# Arrange
	var m := TB.make()
	var dante := TB.unit(m, 1, DANTE, 0)
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var cmd := {"t": "ability", "uid": dante, "idx": 0}
	# Act / Assert
	assert_str(m.validate(1, cmd)).is_equal("")
	TB.to_battle(m)
	assert_str(m.validate(1, cmd)).is_equal(MatchEngine.NO_ABILITY_IN_BATTLE)
	assert_str(m.submit(1, cmd)).is_equal(MatchEngine.NO_ABILITY_IN_BATTLE)


# 2026-12-07c: Arcane Sanct has no ability any more; Preservation Jar stands in for a Power's ability.
# @cards 92
func test_fb14_power_ability_refused_in_battle_allowed_in_recovery() -> void:
	# Arrange
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0)
	var pw := TB.power(m, 1, PRESERVATION_JAR, 0)
	TB.to_turn2(m)
	TB.to_battle(m)
	var cmd := {"t": "ability", "uid": pw, "idx": 0}
	# Act / Assert
	assert_str(m.validate(1, cmd)).is_equal(MatchEngine.NO_ABILITY_IN_BATTLE)
	m.submit(1, {"t": "next_phase"})                          # Recovery Phase
	assert_str(m.validate(1, cmd)).is_equal("")


# @cards 179,82,91
func test_fb14_spells_and_powers_refused_in_battle_allowed_in_setup() -> void:
	# Arrange
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0)
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var spell := TB.card(m, 1, TYRANTS_LANTERN)
	var power := TB.card(m, 1, ARCANE_SANCT)
	var set_spell := TB.set_card(m, 1, TYRANTS_LANTERN, 1)
	var cmds := [{"t": "cast", "uid": spell}, {"t": "power", "uid": power}, {"t": "activate_set", "uid": set_spell}]
	# Act / Assert: legal in the Setup Phase, refused in the Battle Phase.
	for c in cmds:
		assert_str(m.validate(1, c)).override_failure_message(str(c)).is_equal("")
	TB.to_battle(m)
	for c in cmds:
		assert_str(m.validate(1, c)).override_failure_message(str(c)).is_not_empty()


func test_fb14_transform_in_battle_keeps_its_summon_refusal() -> void:
	# Arrange: a Transform action is a Summon, refused in the Battle Phase with its own reason.
	var m := TB.make()
	var edwin := TB.unit(m, 1, EDWIN, 0)
	TB.p1_battle(m)
	var idx := -1
	var abs: Array = m.script_of(edwin)["abilities"]
	for i in abs.size():
		if abs[i].get("transform", false):
			idx = i
	# Act / Assert
	assert_str(m.validate(1, {"t": "ability", "uid": edwin, "idx": idx})).is_equal(MatchEngine.TRANSFORM_MAIN_ONLY)


# @cards 45
func test_fb14_trap_still_springs_in_battle() -> void:
	# Arrange: player 0's Magic Cylinder in column 3 answers player 1's attack (it needs 3 opposing units).
	var m := CF.p1_battle()
	TB.set_card(m, 0, MAGIC_CYLINDER, 2)
	TB.unit(m, 1, MAGE_WATER, 4)
	TB.unit(m, 1, MAGE_WATER, 5)
	var a := TB.unit(m, 1, MAGE_WATER, 2, "atk", 12)
	# Act
	TB.attack(m, a, -1)
	var err := TB.choose(m, ["Activate Dimensional Redirect"])
	# Assert
	assert_str(err).is_empty()
	assert_int(CF.hp(m, 1)).is_equal(GameCore.START_HP - 12)


# @cards 16
func test_fb14_triggered_effect_still_resolves_in_battle() -> void:
	# Arrange: Edwin destroys an opposing unit in battle and gains 1 Rune (a trigger, not an activation).
	var m := TB.make()
	var edwin := TB.unit(m, 1, EDWIN, 0, "atk", 20)
	var foe := TB.unit(m, 0, MAGE_WATER, 0)
	TB.p1_battle(m)
	# Act
	TB.attack(m, edwin, foe)
	for i in 6:
		if m.pending.is_empty():
			break
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert
	assert_str(CF.zone(m, foe)).is_equal("spent")
	assert_int(m.status_count(edwin, "rune")).is_equal(1)


# @cards 36
func test_fb14_view_marks_unit_ability_unavailable_in_battle() -> void:
	# Arrange
	var m := TB.make()
	var dante := TB.unit(m, 1, DANTE, 0)
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.p1_battle(m)
	# Act
	var acts := MatchView.actions_for(m, 1).filter(func(c): return c["t"] == "ability" and int(c["uid"]) == dante)
	# Assert: the action row (GameActionRow) and the bot (BotBrain.candidates) only take "ok" actions.
	assert_int(acts.size()).is_equal(1)
	assert_bool(bool(acts[0]["ok"])).is_false()
	assert_str(String(acts[0]["reason"])).is_equal(MatchEngine.NO_ABILITY_IN_BATTLE)


func test_fb14_bot_never_tries_an_ability_in_battle() -> void:
	# Arrange
	var m := TB.make()
	TB.unit(m, 1, DANTE, 0)
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.p1_battle(m)
	var brain := BotBrain.new(1, 7)
	# Act
	var cands := brain.candidates(m)
	# Assert
	assert_bool(cands.any(func(c): return String(c["t"]) in ["ability", "cast", "power", "activate_set"])).is_false()
