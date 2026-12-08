extends GdUnitTestSuite
## E1 (owner, 7 Dec 2026): opening a transformation from the right-click card details replaces the open
## details instead of stacking a second one on top, so one close closes it fully (it used to step back to the
## card it came from).

const SPAWN := 155          # Symbiote Spawn -> Symbiote Larva -> Symbiote Siphonophore
const LARVA := 156
const SIPHONOPHORE := 157

var host: Control


func before_test() -> void:
	host = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)


func after_test() -> void:
	CardInspector.close_all()


func _open(id: int) -> CardInspector:
	var ins := CardInspector.open(host, MatchView.def_view(id))
	await await_idle_frame()
	return ins


func test_opening_the_next_form_replaces_the_open_details() -> void:
	# Arrange
	var ins: CardInspector = await _open(SPAWN)
	assert_int(CardInspector.open_count()).is_equal(1)
	# Act: click the NEXT stage of the transformation line.
	ins.transform_preview()._open()
	await await_idle_frame()
	# Assert: still one inspector, the same one, now showing Symbiote Larva.
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_object(CardInspector.topmost()).is_same(ins)
	assert_int(int(ins._card.get("id", -1))).is_equal(LARVA)


func test_one_close_after_walking_the_chain_closes_the_details_fully() -> void:
	# Arrange: walk Spawn -> Larva -> Siphonophore.
	var ins: CardInspector = await _open(SPAWN)
	ins.transform_preview()._open()
	await await_idle_frame()
	ins.transform_preview()._open()
	await await_idle_frame()
	assert_int(int(ins._card.get("id", -1))).is_equal(SIPHONOPHORE)
	# Act
	var closed := CardInspector.close_topmost()
	# Assert: nothing is left to step back to.
	assert_bool(closed).is_true()
	assert_int(CardInspector.open_count()).is_equal(0)


func test_an_earlier_stage_can_be_reopened_in_the_same_details() -> void:
	# Arrange: at Larva, the chain still lists Spawn as an earlier stage.
	var ins: CardInspector = await _open(SPAWN)
	ins.transform_preview()._open()
	await await_idle_frame()
	# Act
	ins.transform_preview()._open_id(SPAWN, null)
	await await_idle_frame()
	# Assert
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(ins._card.get("id", -1))).is_equal(SPAWN)
