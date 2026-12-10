extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 in the prompt window: a Fusion summon (an Extra Deck summon made in the prompt
## window) and an effect summon show the Attack / Defense stance buttons with the summoned unit as the pane's card;
## the pick from the opponent's Spent (Into the Void) has no Cancel button.

const TAG_TEAM_X := 12
const POLY := 82
const BASTION_WYRM := 93
const BEAST := 4
const DRAGON := 116
const INTO_THE_VOID := 101

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var me := 0


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	me = m.active
	m.players[me]["ap"] = 9
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[me])
	await await_idle_frame()


func _settle() -> void:
	host.broadcast()
	for i in 4:
		await await_idle_frame()


func _choose_v(v: int) -> void:
	host.handle(me, {"t": "choose", "id": m.pending["id"], "values": [v]})


## The visible stance answer buttons of the prompt pane, as their stance ("atk" / "def").
func _stance_buttons() -> Array:
	var out := []
	for b in gs.prompt.ctx_banner.find_children("*", "Button", true, false):
		if (b as Control).is_visible_in_tree() and b.has_meta("option"):
			var st := GamePromptBanner.stance_of((b as Button).text.replace("✓ ", ""))
			if st != "":
				out.append(st)
	return out


func _cancel_shown() -> bool:
	return gs.prompt.ctx_banner.find_children("*", "", true, false).any(
		func(n): return n is PromptPlate.CancelButton and (n as Control).is_visible_in_tree())


func test_fusion_summon_shows_the_stance_buttons_and_the_fusion_unit() -> void:
	for u in m.field_units(me):
		m.move_to_pile(u, "spent")
	var b := TB.unit(m, me, BEAST, 1, "atk", 20)
	var d := TB.unit(m, me, DRAGON, 2)
	var wyrm := TB.card(m, me, BASTION_WYRM, "extra")
	var poly := TB.card(m, me, POLY)
	host.handle(me, {"t": "cast", "uid": poly})
	for v in [wyrm, b, d, 1]:
		_choose_v(v)
	await _settle()
	assert_str(String(m.pending.get("kind", ""))).is_equal("stance")
	assert_array(_stance_buttons()).contains_exactly(["atk", "def"])
	assert_int(int(gs.prompt.subject_for(gs.pending()).get("uid", -1))).is_equal(wyrm)


func test_effect_summon_shows_the_stance_buttons_without_cancel() -> void:
	for u in m.field_units(me):
		m.move_to_pile(u, "spent")
	var x := TB.unit(m, me, TAG_TEAM_X, 3)
	var dead := TB.card(m, me, TB.WATER, "spent")
	host.handle(me, {"t": "ability", "uid": x, "idx": 0})
	_choose_v(dead)
	if String(m.pending.get("kind", "")) == "slot":
		_choose_v(0)
	await _settle()
	assert_str(String(m.pending.get("kind", ""))).is_equal("stance")
	assert_array(_stance_buttons()).contains_exactly(["atk", "def"])
	assert_bool(_cancel_shown()).is_false()                  # the ability is paid: the summon is committed
	assert_int(int(gs.prompt.subject_for(gs.pending()).get("uid", -1))).is_equal(dead)


func test_into_the_void_pick_has_no_cancel_button() -> void:
	TB.card(m, 1 - me, TB.WATER, "spent")
	var v := TB.card(m, me, INTO_THE_VOID)
	host.handle(me, {"t": "cast", "uid": v})
	await _settle()
	assert_str(String(m.pending.get("kind", ""))).is_equal("select")
	assert_bool(bool(m.pending.get("reveal_pile", false))).is_true()
	assert_bool(_cancel_shown()).is_false()
