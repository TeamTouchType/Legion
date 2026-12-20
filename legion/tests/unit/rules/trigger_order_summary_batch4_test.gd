extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "when two effects trigger from activation, in the buttons that let you decide what to
## trigger first, it shouldn't show you the activation in brackets, it should show you the effect summary in
## brackets, e.g. for Faerie Flight and Travelwarden ... 'Travelwarden (Add rune)'". The game log keeps the trigger.

const FAERIE := 71        # If a Unit moves Zone: apply 4 Medic to this Unit
const TRAVELWARDEN := 75  # If a Unit moves Zone: apply 1 Rune to this Unit


func test_the_effects_summarise_themselves() -> void:
	assert_str(CardScriptText.effect_summary(CardScripts.get_entry(FAERIE)["on"][0]["ops"])).is_equal("Add 4 Medic")
	assert_str(CardScriptText.effect_summary(CardScripts.get_entry(TRAVELWARDEN)["on"][0]["ops"])).is_equal("Add 1 Rune")
	assert_str(CardScriptText.effect_summary([{"op": "draw", "n": 2}])).is_equal("Draw 2")
	assert_str(CardScriptText.effect_summary([{"op": "choose", "sel": {}}, {"op": "status", "target": "$u", "s": "blind", "n": 2}])).is_equal("Apply 2 Blind")
	assert_str(CardScriptText.effect_summary([{"op": "confirm"}])).is_equal("")


func test_the_order_choice_names_what_each_trigger_does() -> void:
	var m := TB.make()
	TB.to_turn2(m)
	var p := m.active
	TB.unit(m, p, FAERIE, 0, "atk")
	TB.unit(m, p, TRAVELWARDEN, 1, "atk")
	var mover := TB.unit(m, p, 1, 3, "atk")
	m.cards[mover]["st"]["nimble"] = 1
	assert_str(m.submit(p, {"t": "move", "uid": mover})).is_equal("")
	# The adjacent empty zone.
	assert_str(String(m.pending.get("kind", ""))).is_not_equal("")
	assert_str(m.submit(p, {"t": "choose", "id": m.pending["id"], "indices": [0]})).is_equal("")
	assert_str(String(m.pending.get("kind", ""))).is_equal("order")
	var labels: Array = m.pending["options"].map(func(o): return String(o["label"]))
	labels.sort()
	assert_array(labels).is_equal(["Faerie Flight (Add 4 Medic)", "%s (Add 1 Rune)" % CardDB.get_def(TRAVELWARDEN)["name"]])
