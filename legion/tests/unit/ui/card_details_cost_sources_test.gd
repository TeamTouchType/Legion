extends GdUnitTestSuite
## Owner, 11 Dec 2026 (#11): "Like with atk/def modifications we list the source in the details pane, we should do
## the same for cost modifications". GameCore.cost_parts names each change to a card's cost; the card view carries
## them as "cost_parts" and the details pane and the Card Details modal list them with the ATK / DEF changes.

const COUNCIL := 139             # Magical Council: your Spells cost 1 AP less
const SWEEPER := 230             # Contracted Sweeper, a 1 AP Spell
const LONE_WARRIOR := 38         # a 2 AP Unit
const TYDE := 172                # Tyde: a card in Hand costs 1 AP less this turn
const LEAH := 224                # Leah: once per turn a card in Hand permanently costs 1 AP less
const STREET_VENOM := 182        # permanently costs +1 AP when it leaves the Field
const OBSESSIVE := 229           # your cards cost -1 AP this turn
const KINGPIN := 218             # a 3 AP Unit


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## The printed cost plus every listed change is the live cost (each line ends in its signed number of AP).
func _assert_parts_add_up(m: MatchEngine, uid: int) -> void:
	var total := int(CardDB.get_def(int(m.cards[uid]["id"]))["cost"])
	for p in m.cost_parts(uid):
		var rx := RegEx.create_from_string("([+-]\\d+) AP")
		total += int(rx.search(String(p)).get_string(1))
	assert_int(maxi(total, 0)).is_equal(m.current_cost(uid))


func test_an_unchanged_card_lists_no_cost_sources() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, LONE_WARRIOR)
	assert_array(m.cost_parts(c)).is_empty()
	assert_bool(MatchView.card_view(m, c, 0).has("cost_parts")).is_false()


func test_a_cost_power_is_named() -> void:
	var m := TB.make()
	TB.power(m, 0, COUNCIL)
	var s := TB.card(m, 0, SWEEPER)
	assert_int(m.current_cost(s)).is_equal(0)
	assert_array(m.cost_parts(s)).contains_exactly(["Magical Council -1 AP"])
	assert_array(MatchView.card_view(m, s, 0)["cost_parts"]).contains_exactly(["Magical Council -1 AP"])
	_assert_parts_add_up(m, s)


func test_a_permanent_change_names_the_card_that_made_it() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, LONE_WARRIOR)
	var leah := TB.special(m, 0, LEAH, 0)
	_answer_all(m)
	TB.ability(m, leah)
	TB.choose_uids(m, [c])
	_answer_all(m)
	assert_int(m.current_cost(c)).is_equal(1)
	assert_array(m.cost_parts(c)).contains_exactly(["Leah, Head Councillor of The Order -1 AP (permanent)"])
	_assert_parts_add_up(m, c)


func test_a_this_turn_change_names_the_card_that_made_it() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, LONE_WARRIOR)
	TB.special(m, 0, TYDE, 0)
	TB.choose_uids(m, [c])
	_answer_all(m)
	assert_int(m.current_cost(c)).is_equal(1)
	assert_array(m.cost_parts(c)).contains_exactly(["Tyde, Councillor of The Order -1 AP (this turn)"])
	_assert_parts_add_up(m, c)


func test_a_card_raising_its_own_cost_names_itself() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, TB.FILLER, 0)
	var spell := TB.cast(m, 0, STREET_VENOM)
	TB.choose_uids(m, [u])
	assert_int(m.current_cost(spell)).is_equal(1)
	assert_array(m.cost_parts(spell)).contains_exactly(["Street Venom +1 AP (permanent)"])


func test_a_this_turn_change_to_every_card_in_hand_is_named() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, KINGPIN)
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(2)
	assert_array(m.cost_parts(h)).contains_exactly(["Obsessive Gratification -1 AP (this turn)"])
	_assert_parts_add_up(m, h)


## A change made on the opponent's turn lasts to the end of the owner's next turn, and says so.
func test_an_off_turn_change_says_it_lasts_to_your_next_turn() -> void:
	var m := TB.make()
	var c := TB.card(m, 1, KINGPIN)
	m.call("_op_cost_turn", {"src": TB.card(m, 1, TYDE), "vars": {"c": [c]}, "ctl": 1}, {"target": "$c", "n": -1})
	assert_array(m.cost_parts(c)).contains_exactly(["Tyde, Councillor of The Order -1 AP (until your next turn ends)"])
	m.turn += 1
	assert_array(m.cost_parts(c)).contains_exactly(["Tyde, Councillor of The Order -1 AP (this turn)"])
	m.turn += 1
	assert_array(m.cost_parts(c)).is_empty()


func test_a_change_with_no_recorded_source_reads_effect() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, KINGPIN)
	m.cards[c]["cost_p"] = 1
	assert_array(m.cost_parts(c)).contains_exactly(["Effect +1 AP (permanent)"])


func test_the_details_pane_lists_a_spells_cost_sources_under_its_cost() -> void:
	var m := TB.make()
	TB.power(m, 0, COUNCIL)
	var v := MatchView.card_view(m, TB.card(m, 0, SWEEPER), 0)
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.show_card(v)
	assert_int(p.count_text("Magical Council -1 AP")).is_equal(1)
	var names := p.get_children().map(func(n): return String(n.name))
	assert_int(names.find("Modifiers")).is_greater(names.find("Stats"))


func test_the_details_pane_lists_a_units_cost_sources_with_its_stat_changes() -> void:
	var v := {"uid": 3, "id": 1, "name": "Basic Mage", "category": "basic_unit", "cost_kind": "ap", "cost": 0, "printed_cost": 1,
		"zone": "hand", "face_up": true, "statuses": {}, "text": "", "support": "full", "race": "Mage", "type": "Water",
		"printed_atk": 8, "printed_def": 8, "atk": 8, "def": 8, "cost_parts": ["Reinforcements -1 AP"]}
	for gilt in [true, false]:
		var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
		p.gilt = gilt
		p.show_card(v)
		assert_int(p.count_text("Reinforcements -1 AP")).override_failure_message("gilt %s" % gilt).is_equal(1)
	assert_array(CardDetailsPanel.change_parts(v)).contains_exactly(["Reinforcements -1 AP"])


func test_the_card_details_modal_lists_cost_sources_too() -> void:
	var m := TB.make()
	TB.power(m, 0, COUNCIL)
	var v := MatchView.card_view(m, TB.card(m, 0, SWEEPER), 0)
	var info: CardInfo = auto_free(CardInfo.new())
	info.show_card(v)
	assert_bool(info.sections.has("modifiers")).is_true()
