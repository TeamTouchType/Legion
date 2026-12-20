extends GdUnitTestSuite
## A repeated message keeps its full time, and an answer picked ahead only goes to the prompt it was picked for.

const Recorder := preload("res://tests/tools/prompt_recorder.gd")
const FUSION_UID := 9001

var rec: Recorder


func before_test() -> void:
	rec = Recorder.new(self)
	await rec.open_screen(Vector2(1600, 1000))


func after_test() -> void:
	await rec.close_screen()
	UIStyle.reduce_motion = false


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


# ---------------------------------------------------------------- the toast

func test_a_repeated_message_stays_its_full_time() -> void:
	var notices := rec.gs.notices
	notices.show_toast("Cannot overpay", UIStyle.BAD, 0.4)
	await _seconds(0.2)
	notices.show_toast("Cannot overpay", UIStyle.BAD, 1.4)
	await _seconds(0.5)   # the first one's time is over
	assert_bool(notices.toast.visible).is_true()
	assert_str(notices.toast.text).is_equal("Cannot overpay")
	await _seconds(1.2)
	assert_bool(notices.toast.visible).is_false()


func test_a_message_shown_again_after_a_command_stays_its_full_time() -> void:
	var notices := rec.gs.notices
	notices.show_toast("Not enough AP", UIStyle.BAD, 0.4)
	notices.hide_toast()
	notices.show_toast("Not enough AP", UIStyle.BAD, 1.4)
	await _seconds(0.7)
	assert_bool(notices.toast.visible).is_true()


# ---------------------------------------------------------------- the Fusion unit chosen ahead

## A choice `id` of mine between two Extra Deck units; the one chosen ahead is option 1.
func _fusion_prompt(id: int) -> Dictionary:
	var opts := []
	for i in 2:
		var c := MatchView.def_view(13 + i)
		c["uid"] = FUSION_UID - 1 + i
		c["zone"] = "extra"
		opts.append({"i": i, "label": String(c["name"]), "card": c})
	return {"id": id, "mine": true, "player": 0, "kind": "select", "prompt": "Choose a Fusion unit to summon.", "options": opts,
		"min": 1, "max": 1, "cancellable": true, "min_total": 0}


func _open_prompt(id: int) -> void:
	var stored: Dictionary = Recorder.load_views("res://tests/fixtures/prompts/views.bin")[0]
	var entry: Dictionary = stored.duplicate(true)
	entry["you"] = 0
	entry["match"]["pending"] = {}
	rec.show_view(entry)
	await rec.frames(2)
	rec.seat.sent.clear()
	rec.gs.mv["pending"] = _fusion_prompt(id)
	rec.gs.fusion.intent = {"fu": FUSION_UID, "at": Time.get_ticks_msec()}
	rec.gs.prompt.render()


func test_the_unit_chosen_ahead_answers_its_prompt() -> void:
	await _open_prompt(501)
	await rec.frames(2)
	assert_array(rec.seat.sent).is_equal([{"t": "choose", "id": 501, "indices": [1]}])


func test_the_unit_chosen_ahead_never_answers_another_prompt() -> void:
	await _open_prompt(501)
	rec.gs.mv["pending"] = _fusion_prompt(502)   # another choice takes its place before the answer goes out
	await rec.frames(2)
	assert_array(rec.seat.sent).is_empty()
