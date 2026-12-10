extends GdUnitTestSuite
## The owner's status sheet of 9 Dec 2026 (rules/sources/RLDB Master - status.csv; design/card-database-update-2026-12-09.md):
## in-game names and descriptions are the sheet's verbatim, Eternal is called Shield, and the rules that changed
## (Retain decays at the start of its owner's turn; Paralyse blocks forced Stance changes; Cleanse / Curse precedence).

const MAGE_WATER := 1
const EARTHQUAKE := 104            # Spell: change one of your opponent's Units to Defence Stance
const DRAGON_RIDER := 135
const BASTION := 93                # a Dragon to protect the Rider
const STATUS_CSV := "rules/sources/RLDB Master - status.csv"


## The owner's status sheet, read from the repo copy the importer uses: [{id, name, type, description}].
func _sheet() -> Array:
	var path := ProjectSettings.globalize_path("res://").path_join("..").path_join(STATUS_CSV)
	var f := FileAccess.open(path, FileAccess.READ)
	assert_object(f).override_failure_message("missing " + path).is_not_null()
	var head := f.get_csv_line()
	var out := []
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < head.size():
			continue
		var r := {}
		for i in head.size():
			r[head[i]] = row[i]
		out.append(r)
	return out


func test_every_status_description_and_name_is_the_sheet_verbatim() -> void:
	var rows := _sheet()
	assert_int(rows.size()).is_equal(15)
	# Owner, 10 Dec 2026 (b) #9: Reveal is not a status any more; the sheet's row is not imported.
	assert_bool(CardDB.STATUS_HELP.has("reveal")).is_false()
	assert_bool(CardDB.STATUS_ORDER.has("reveal") or CardDB.is_debuff("reveal")).is_false()
	for r in rows:
		if r["id"] == "reveal":
			continue
		var key: String = "eternal" if r["id"] == "shield" else String(r["id"])
		assert_str(String(CardDB.STATUS_HELP.get(key, ""))).override_failure_message(key).is_equal(String(r["description"]))
		assert_str(StatusHelp.describe(key)).is_equal(String(r["description"]))
		assert_str(StatusHelp.describe(key, true)).is_equal(String(r["description"]))
		assert_str(StatusHelp.describe(key, false)).is_equal(String(r["description"]))
		assert_str(CardDB.status_name(key)).is_equal(String(r["name"]))
		if key != "rune":
			assert_bool(CardDB.is_buff(key) if r["type"] == "buff" else CardDB.is_debuff(key)).override_failure_message(key).is_true()


func test_shield_is_the_name_the_player_reads_for_eternal() -> void:
	assert_str(CardDB.status_name("eternal")).is_equal("Shield")
	assert_str(CardStatusIcons.label_for("eternal", 2)).is_equal("Shield ×2")
	assert_str(GamePromptBanner.status_key_of("1 Shield")).is_equal("eternal")
	assert_str(StatusHelp.key_at("Apply 1 Shield to this Unit.", 9)).is_equal("eternal")
	assert_str(String(CardScripts.ANY_BUFF[0]["label"])).is_equal("1 Shield")
	for c in CardDB.all():
		for k in ["condition", "on_summon", "on_field", "on_destruction", "transform", "description"]:
			assert_str(String(c.get(k, ""))).override_failure_message(str(c["id"])).not_contains("Eternal")


func test_shield_log_line_names_shield() -> void:
	var m := TB.make()
	var bw := TB.unit(m, 0, BASTION, 0)
	m.apply_status(bw, "eternal", 1)
	TB.kill(m, bw, 1)
	assert_bool(m.unit_on_field(bw)).is_true()
	assert_str(TB.log_text(m)).contains("Shield prevents the destruction")


# ------------------------------------------------------------ Retain

func test_retain_keeps_the_card_and_decays_at_the_start_of_its_owners_turn() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, MAGE_WATER, "hand")
	m.apply_status(c, "retain", 1)
	m.submit(0, {"t": "next_phase"})            # Recovery Phase (no Battle Phase on turn 1)
	m.submit(0, {"t": "next_phase"})            # end of turn: kept, Retain not reduced yet
	assert_str(String(m.cards[c]["zone"])).is_equal("hand")
	assert_int(m.status_count(c, "retain")).is_equal(1)
	CF.end_turn(m)                              # player 1's turn ends; player 0's turn starts
	assert_int(m.active).is_equal(0)
	assert_int(m.status_count(c, "retain")).is_equal(0)
	assert_str(String(m.cards[c]["zone"])).is_equal("hand")


# ------------------------------------------------------------ Paralyse

func test_paralyse_blocks_a_stance_change_forced_by_an_effect() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 0, "atk")
	m.apply_status(foe, "paralyse", 1)
	TB.cast(m, 0, EARTHQUAKE)
	TB.choose_uids(m, [foe])
	for i in 6:
		if m.pending.is_empty():
			break
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})
	assert_str(String(m.cards[foe]["stance"])).is_equal("atk")
	assert_str(TB.log_text(m)).contains("is Paralysed and cannot change Stance")


func test_paralysed_dragon_rider_is_not_forced_to_defence() -> void:
	var m := TB.make()
	var rider := TB.unit(m, 0, DRAGON_RIDER, 3, "atk")
	m.apply_status(rider, "paralyse", 1)
	TB.unit(m, 0, BASTION, 0)                   # a Dragon now protects the Rider
	m.run()
	assert_str(String(m.cards[rider]["stance"])).is_equal("atk")
	m.decrement_status(rider, "paralyse")
	m.run()
	assert_str(String(m.cards[rider]["stance"])).is_equal("def")


# ------------------------------------------------------------ Cleanse / Curse

func test_cleanse_applied_to_a_unit_with_debuffs_removes_them_at_once() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(u, "poison", 3)
	m.apply_status(u, "blind", 1)
	m.apply_status(u, "cleanse", 1)
	assert_bool(m.has_any_debuff(u)).is_false()
	assert_int(m.status_count(u, "cleanse")).is_equal(0)


func test_cleanse_already_on_a_unit_takes_precedence_over_curse() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(u, "cleanse", 1)
	m.apply_status(u, "curse", 1)
	assert_int(m.status_count(u, "curse")).is_equal(0)
	assert_int(m.status_count(u, "cleanse")).is_equal(0)


func test_curse_already_on_a_unit_takes_precedence_over_cleanse() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(u, "curse", 1)
	m.apply_status(u, "cleanse", 1)
	assert_int(m.status_count(u, "cleanse")).is_equal(0)
	assert_int(m.status_count(u, "curse")).is_equal(0)


func test_curse_applied_to_a_unit_with_buffs_removes_them_but_not_runes() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(u, "nimble", 2)
	m.apply_status(u, "eternal", 1)
	m.apply_status(u, "rune", 2)
	m.apply_status(u, "curse", 1)
	assert_bool(m.has_any_buff(u)).is_false()
	assert_int(m.status_count(u, "curse")).is_equal(0)
	assert_int(m.status_count(u, "rune")).is_equal(2)
