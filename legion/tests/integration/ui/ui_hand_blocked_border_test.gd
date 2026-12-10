extends GdUnitTestSuite
## Owner, 10 Dec 2026: "any card you can't play because of an effect as opposed to not enough AP should have a glowing
## red border like the blue one but red, and it should not be pulsing, also the card should be greyed out like when you
## can't afford it, but the cost should remain yellow not grey" (Bahatia's Type lock, Mark of Desire's 0 Cost rule ...).
## The engine lists such cards in the owner's view (MatchView "hand_blocked", GameCore.effect_block_reason) and the
## hand draws them with CardOverlays.blocked_glow.

const PHYS_MAGE := 115             # Basic Mage (Physical): Bahatia (Physical) blocks it
const WATER_MAGE := 1
const KINGPIN := 218               # cost 3: unaffordable with 1 AP
const BAHATIA := 141

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


## Three new hand cards for the active player: one Bahatia blocks, one normal, one unaffordable (1 AP).
func _stage() -> Dictionary:
	var me := m.active
	TB.unit(m, 1 - me, BAHATIA, 0)
	var out := {"blocked": TB.card(m, me, PHYS_MAGE), "normal": TB.card(m, me, WATER_MAGE), "dear": TB.card(m, me, KINGPIN)}
	m.players[me]["ap"] = 1
	host.broadcast()
	await await_millis(300)
	return out


func _w(uid: int) -> CardWidget:
	return gs.hand.items[uid]["widget"]


func test_a_card_an_effect_blocks_has_the_steady_red_border_and_a_gold_cost() -> void:
	var u := await _stage()
	var w := _w(u["blocked"])
	assert_bool(w.blocked).is_true()
	assert_bool(w.is_ready_on()).is_false()
	assert_bool(CardOverlays.marks(w, false)["blocked"]).is_true()
	assert_bool(w.unaffordable).is_false()                      # the cost gem stays gold
	assert_object(w.self_modulate).is_equal(Color(0.8, 0.8, 0.8, 1.0))   # greyed like an unpayable card
	assert_bool(w.is_processing()).is_false()                    # never pulsing


func test_normal_and_unaffordable_cards_are_not_red() -> void:
	var u := await _stage()
	var n := _w(u["normal"])
	var d := _w(u["dear"])
	assert_bool(n.blocked).is_false()
	assert_bool(n.is_ready_on()).is_true()                       # 1 AP pays for the Basic Mage
	assert_bool(d.blocked).is_false()
	assert_bool(d.unaffordable).is_true()
	assert_bool(CardOverlays.marks(d, false)["blocked"]).is_false()


func test_red_wins_over_unaffordable() -> void:
	var u := await _stage()
	m.players[m.active]["ap"] = 0
	host.broadcast()
	await await_millis(200)
	var w := _w(u["blocked"])
	assert_bool(w.blocked).is_true()
	assert_bool(w.unaffordable).is_false()
	assert_bool(_w(u["normal"]).unaffordable).is_true()


func test_the_border_goes_when_the_block_ends() -> void:
	var u := await _stage()
	for b in m.field_units(1 - m.active):
		m.move_to_pile(b, "spent")
	host.broadcast()
	await await_millis(200)
	assert_bool(_w(u["blocked"]).blocked).is_false()


func test_blocked_glow_is_red_and_does_not_breathe() -> void:
	assert_float(CardOverlays.BLOCKED.r).is_greater(0.9)
	assert_float(CardOverlays.BLOCKED.g).is_less(0.3)
	assert_float(CardOverlays.BLOCKED.b).is_less(0.3)
	# 10 Dec 2026: the changed-cost inks are saturated (more obvious than the pale stat pair).
	assert_float(GiltCardFace.COST_UP_INK.s).is_greater(0.85)
	assert_float(GiltCardFace.COST_DOWN_INK.s).is_greater(0.85)
	assert_bool(GiltCardFace.COST_UP_INK.g > GiltCardFace.COST_UP_INK.r * 2.0).is_true()
	assert_bool(GiltCardFace.COST_DOWN_INK.r > GiltCardFace.COST_DOWN_INK.g * 2.0).is_true()
