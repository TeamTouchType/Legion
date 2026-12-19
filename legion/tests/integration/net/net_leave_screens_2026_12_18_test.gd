extends GdUnitTestSuite
## Owner, 18 Dec 2026 (#7): "we were on the reward screen, then I left the game and saved then my opponent saw a bugged
## modal that took the full size of the screen and couldn't see anything/interact with anything". Every way a player can
## leave an online series, seen on the other player's real screen: the panel is a small centred one, all inside the
## window, with a button that leaves. Story: design/owner-feedback-2026-12-18.md #7.

const PORT := 24817
const DIR := "user://test_saves_leave_1218"
const WINDOW := Vector2(1600, 1000)
## The tallest the pause panel may be (its title, two lines of text and its buttons).
const MAX_PANEL_H := 420.0

var host: NetSession
var client: NetSession
var gs: GameScreen
var roots: Array = []


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	for n in ["H", "C"]:
		var r := Node.new()
		r.name = n
		add_child(r)
		roots.append(r)
	host = NetSession.new()
	roots[0].add_child(host)
	client = NetSession.new()
	roots[1].add_child(client)


func after_test() -> void:
	if gs != null and is_instance_valid(gs):
		gs.queue_free()
	gs = null
	for n in roots:
		if is_instance_valid(n):
			n.queue_free()
	roots = []
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])
	for i in 5:
		await get_tree().process_frame


func _wait(cond: Callable, frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 1000 / 60
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _settle(n: int = 12) -> void:
	for i in n:
		await get_tree().process_frame


## A series over ENet at `stage` ("decks", "game" or "rewards"), with a real GameScreen on `watcher`'s seat.
func _at(stage: String, watcher: String) -> void:
	assert_str(host.host_enet(PORT, {"seed": 5, "best_of": 3})).is_empty()
	assert_str(client.join_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not client.local_seat.last_view.is_empty())).is_true()
	if stage != "decks":
		host.local_seat.send({"t": "pick_starter", "index": 0})
		client.local_seat.send({"t": "pick_starter", "index": 1})
		assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	if stage == "rewards":
		client.local_seat.send({"t": "concede"})
		assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_REWARDS)).is_true()
	var want: String = host.series.stage
	assert_bool(await _wait(func(): return String(client.local_seat.last_view.get("stage", "")) == want)).is_true()
	gs = GameScreen.new()
	gs.size = WINDOW
	add_child(gs)
	await gs.attach(host.local_seat if watcher == "host" else client.local_seat)
	await _settle()


## The leaver's session closes, as the main menu does when its screen goes.
func _client_gone() -> void:
	client._reconnect_timer.stop()
	client.host_gone = true
	client.api.multiplayer_peer.close()
	assert_bool(await _wait(func(): return host.remote_peer == 0)).is_true()
	await _settle()


func _host_gone() -> void:
	host.api.multiplayer_peer.close()
	assert_bool(await _wait(func(): return client.host_gone)).is_true()
	await _settle()


## The pause panel shows, small and centred, wholly inside the window, and its leave button can be pressed.
func _assert_panel_fits() -> void:
	var o := gs.overlays
	assert_bool(o.pause_dim.is_visible_in_tree()).is_true()
	var r := o.pause_panel.get_global_rect()
	assert_float(r.size.y).is_less_equal(MAX_PANEL_H)
	assert_bool(Rect2(gs.global_position, gs.size).encloses(r)).is_true()
	assert_float(r.get_center().y).is_equal_approx(gs.get_global_rect().get_center().y, 2.0)
	var leave := o.pause_box.find_child("LeaveMatch", true, false) as BaseButton
	assert_object(leave).is_not_null()
	assert_bool(r.encloses(leave.get_global_rect())).is_true()
	assert_bool(leave.disabled).is_false()


func _panel_text() -> String:
	return " ".join(gs.overlays.pause_box.find_children("*", "Label", true, false).map(func(l): return (l as Label).text))


func test_guest_saves_and_leaves_during_rewards_host_sees_a_small_panel(timeout := 60000) -> void:
	await _at("rewards", "host")
	client.local_seat.send({"t": "suspend"})
	assert_bool(await _wait(func(): return host.opponent_suspended)).is_true()
	await _client_gone()
	_assert_panel_fits()
	# The host's view refreshes every second while the guest is away: the panel stays as it is.
	for i in 3:
		host._send_view(0)
		await _settle(4)
	_assert_panel_fits()


func test_host_saves_and_leaves_during_rewards_guest_sees_a_small_panel(timeout := 60000) -> void:
	await _at("rewards", "client")
	host.local_seat.send({"t": "suspend"})
	assert_bool(await _wait(func(): return client.host_suspended)).is_true()
	await _host_gone()
	_assert_panel_fits()


func test_a_player_who_saves_is_shown_as_gone_before_the_connection_closes(timeout := 60000) -> void:
	await _at("rewards", "client")
	host.local_seat.send({"t": "suspend"})
	assert_bool(await _wait(func(): return client.host_suspended)).is_true()
	await _settle()
	_assert_panel_fits()


func test_guest_drops_during_rewards_host_sees_a_small_panel(timeout := 60000) -> void:
	await _at("rewards", "host")
	await _client_gone()
	_assert_panel_fits()


func test_guest_drops_during_the_deck_choice_host_sees_a_small_panel(timeout := 60000) -> void:
	await _at("decks", "host")
	await _client_gone()
	_assert_panel_fits()


func test_guest_drops_during_a_duel_host_sees_a_small_panel(timeout := 60000) -> void:
	await _at("game", "host")
	await _client_gone()
	_assert_panel_fits()


func test_the_panel_refits_when_the_window_changes_size(timeout := 60000) -> void:
	await _at("rewards", "host")
	await _client_gone()
	gs.size = Vector2(2400, 1000)
	await _settle()
	_assert_panel_fits()


func test_host_left_panel_goes_straight_to_the_main_menu(timeout := 60000) -> void:
	await _at("rewards", "client")
	host.local_seat.send({"t": "suspend"})
	assert_bool(await _wait(func(): return client.host_suspended)).is_true()
	await _host_gone()
	assert_str(_panel_text()).contains("Host left")
	assert_object(gs.overlays.pause_box.find_child("PauseElapsed", true, false)).is_null()   # nobody is coming back
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	(gs.overlays.pause_box.find_child("LeaveMatch", true, false) as BaseButton).pressed.emit()
	assert_bool(await _wait(func(): return left[0], 120)).is_true()
	assert_object(gs.menu.dialog()).is_null()


func test_guest_forfeits_during_rewards_host_gets_the_result_not_a_pause(timeout := 60000) -> void:
	await _at("rewards", "host")
	client.local_seat.send({"t": "forfeit_series"})
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_OVER)).is_true()
	await _client_gone()
	assert_bool(gs.overlays.pause_dim.visible).is_false()
	assert_bool(gs.overlays.overlay.visible).is_true()
	assert_str(gs.overlays.overlay.mode).is_equal("modal")
