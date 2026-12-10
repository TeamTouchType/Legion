extends GdUnitTestSuite
## Game history in the cloud (owner, 10 Dec 2026 b: "Game history should sync to the cloud yes"; HistorySync,
## RunHistory.merge). The history has its own document, player_history/{hash}, beside the statistics' player_stats/{hash}
## (same Steam-hash link, same protocol), so builds that know nothing of it can never erase it. Against a scripted
## transport (no network): link, pull, merge by record id, push with an updateTime precondition, a lost race, offline,
## refusals, hostile cloud copies, the body cap, accounts, and the Telemetry wiring. Deterministic: injected clocks.

const ROOT := "user://test_telemetry/history_sync"
const HASH := "0123456789abcdef0123456789abcdef"
const OTHER := "fedcba9876543210fedcba9876543210"
const BASE := "http://127.0.0.1:8180/v1/projects/p/databases/(default)/documents"
const T0 := 1765000000

var now: Array = [1_700_000_000_000]
var net: TelemetryFakeTransport
var auth: TelemetryAuth
var saved_dir: String
var saved_settings: String
var saved_provider: Callable
var saved_history_path: String


func before_test() -> void:
	saved_history_path = RunHistory.PATH
	RunHistory.PATH = ROOT.path_join("run_history.json")
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT)
	RunHistory.forget()
	PlayerStats.clear()
	saved_dir = Telemetry.DIR
	saved_settings = Telemetry.SETTINGS_PATH
	saved_provider = Telemetry.steam_id_provider
	Telemetry.DIR = ROOT
	Telemetry.SETTINGS_PATH = ROOT.path_join("ui_settings.cfg")
	net = TelemetryFakeTransport.new()
	auth = TelemetryAuth.new(net, "http://a/signup", "http://a/token", ROOT.path_join("cred.cfg"))
	auth.now_ms = func() -> int: return now[0]


func after_test() -> void:
	Telemetry.DIR = saved_dir
	Telemetry.SETTINGS_PATH = saved_settings
	Telemetry.steam_id_provider = saved_provider
	Telemetry.instance = null
	RunHistory.clear()
	RunHistory.PATH = saved_history_path
	RunHistory.forget()
	PlayerStats.PATH = PlayerStats.TEST_PATH
	PlayerStats.clear()
	_wipe(ROOT)
	StatsSync.set_status("local")


func _wipe(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	for d in da.get_directories():
		_wipe(path.path_join(d))
	for f in da.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


# ------------------------------------------------------------------ fixtures

## A campaign record `id` that ended at Unix time `t`.
func _rec(id: String, t: int, result: String = "victory", floor_no: int = 12) -> Dictionary:
	return {"id": id, "kind": "campaign", "result": result, "t": t, "secs": 1800, "title": "Campaign", "gems": 120,
		"deck": [13, 18, 35], "upgrades": [[], ["atk"], []], "seed": "HSTRY234", "floor": floor_no, "floors": 12,
		"hp": 30, "max_hp": 60, "elites": 1, "path": ["combat", "elite", "boss"], "boss": "The Lich", "foe": ""}


## A series record `id` that ended at Unix time `t`.
func _series(id: String, t: int) -> Dictionary:
	return {"id": id, "kind": "series", "result": "defeat", "t": t, "secs": 900, "title": "vs Mira", "gems": 0,
		"deck": [13], "upgrades": [[]], "opp": "Mira", "mode": "steam", "best_of": 3, "score": [1, 2], "art": 78,
		"deck_name": "Embers", "games": [{"won": true, "hp": [10, 0], "turns": 8, "mvp": 13, "events": ["draft"],
			"forfeit": false}]}


## A history holding `rows`.
func _history(rows: Array) -> Dictionary:
	var d := RunHistory.empty()
	d["runs"] = rows
	return RunHistory.sanitize(d)


## Puts `rows` in this computer's history file.
func _local(rows: Array) -> void:
	for r in rows:
		RunHistory.add(r)


func _sync() -> HistorySync:
	var s := HistorySync.new(net, auth, BASE, HASH, ROOT.path_join("stats_sync.cfg"))
	s.now_ms = func() -> int: return now[0]
	s.rng.seed = 1
	return s


## Runs ticks (advancing the clock a second each) until the transport is idle and nothing is due.
func _run(s: HistorySync, ticks: int = 12) -> void:
	for i in ticks:
		s.tick()
		now[0] += 1000


func _body(req: Dictionary) -> Dictionary:
	return JSON.parse_string(String(req.get("body", "{}")))


## A Firestore REST document holding history `h` (its shared part) at revision `rev`.
func _doc(h: Dictionary, rev: int, update_time: String) -> Dictionary:
	return _raw_doc(RunHistory.shared(h), rev, update_time)


## A Firestore REST document whose body is any JSON value `body` (hostile copies).
func _raw_doc(body, rev: int, update_time: String) -> Dictionary:
	var enc := StatsSync.encode_body(body if body is Dictionary else {"runs": body})
	return {"name": "x", "updateTime": update_time, "fields": {"schema_version": {"integerValue": "1"},
		"steam_hash": {"stringValue": HASH}, "uid": {"stringValue": "other"}, "rev": {"integerValue": str(rev)},
		"enc": {"stringValue": "gzip64"}, "raw_len": {"integerValue": str(enc[1])}, "body": {"stringValue": enc[0]}}}


func _commit_ok(update_time: String) -> Dictionary:
	return {"writeResults": [{"updateTime": update_time}], "commitTime": update_time}


func _commits() -> Array:
	return net.requests.filter(func(r): return String(r["url"]).ends_with(":commit"))


## The runs of a pushed write's body.
func _pushed_runs(req: Dictionary) -> Array:
	var f: Dictionary = _body(req)["writes"][0]["update"]["fields"]
	var back = JSON.parse_string(StatsSync.decode_body("gzip64", String(f["body"]["stringValue"])))
	return back["runs"]


func _ids(rows: Array) -> Array:
	return rows.map(func(r): return String(r["id"]))


# ------------------------------------------------------------------ merge (pure)

func test_merge_is_the_union_by_record_id() -> void:
	var a := _history([_rec("c:a", T0), _rec("c:both", T0 + 5)])
	var b := _history([_rec("c:b", T0 + 2), _rec("c:both", T0 + 5)])
	var m := RunHistory.merge(a, b)
	assert_array(_ids(m["runs"])).is_equal(["c:a", "c:b", "c:both"])   # oldest first, each id once


func test_merge_is_commutative_and_idempotent() -> void:
	var a := _history([_rec("c:a", T0), _rec("c:x", T0 + 3), _series("s:k", T0 + 3)])
	var b := _history([_rec("c:b", T0 + 1), _rec("c:x", T0 + 3, "defeat", 4)])
	var ab := RunHistory.merge(a, b)
	var ba := RunHistory.merge(b, a)
	assert_str(RunHistory.signature(ab)).is_equal(RunHistory.signature(ba))
	assert_str(RunHistory.signature(RunHistory.merge(ab, ab))).is_equal(RunHistory.signature(ab))
	assert_str(RunHistory.signature(RunHistory.merge(ab, b))).is_equal(RunHistory.signature(ab))


func test_on_the_same_id_the_newer_record_is_kept() -> void:
	var old := _rec("c:same", T0, "abandoned", 3)
	var newer := _rec("c:same", T0 + 60, "victory", 12)
	for pair in [[old, newer], [newer, old]]:
		var m := RunHistory.merge(_history([pair[0]]), _history([pair[1]]))
		assert_int((m["runs"] as Array).size()).is_equal(1)
		assert_str(String(m["runs"][0]["result"])).is_equal("victory")
		assert_int(int(m["runs"][0]["t"])).is_equal(T0 + 60)


func test_merge_keeps_the_newest_max_runs_by_date() -> void:
	var a: Array = []
	var b: Array = []
	for i in RunHistory.MAX_RUNS:
		a.append(_rec("c:a%03d" % i, T0 + 2 * i))
		b.append(_rec("c:b%03d" % i, T0 + 2 * i + 1))
	var m := RunHistory.merge(_history(a), _history(b))
	var rows: Array = m["runs"]
	assert_int(rows.size()).is_equal(RunHistory.MAX_RUNS)
	assert_int(int(rows[0]["t"])).is_equal(T0 + RunHistory.MAX_RUNS)        # the oldest 100 of 200 are gone
	assert_int(int(rows[-1]["t"])).is_equal(T0 + 2 * RunHistory.MAX_RUNS - 1)


func test_merge_keeps_this_computers_open_series_and_account_only() -> void:
	var a := _history([_rec("c:a", T0)])
	a["account"] = HASH
	a["open"] = {"sv_live": {"secs": 30, "events": {}, "t": T0}, "sv_done": {"secs": 10, "events": {}, "t": T0}}
	var b := _history([_series("s:sv_done", T0 + 9)])
	b["account"] = OTHER
	b["open"] = {"sv_cloud": {"secs": 99, "events": {}, "t": T0}}
	var m := RunHistory.merge(a, b)
	assert_str(String(m["account"])).is_equal(HASH)
	# A series another computer already recorded is no longer open here; the cloud's open entries never come in.
	assert_array((m["open"] as Dictionary).keys()).is_equal(["sv_live"])


func test_the_shared_part_holds_the_records_only() -> void:
	var h := _history([_rec("c:a", T0)])
	h["account"] = HASH
	h["open"] = {"sv": {"secs": 1, "events": {}, "t": T0}}
	var sh := RunHistory.shared(h)
	assert_array(sh.keys()).contains_exactly_in_any_order(["version", "runs"])
	# The signature does not depend on the order the records are listed in.
	var flipped := h.duplicate(true)
	(flipped["runs"] as Array).reverse()
	assert_str(RunHistory.signature(flipped)).is_equal(RunHistory.signature(h))


func test_the_cloud_copy_never_names_the_opponent() -> void:
	# Opponents' names are another player's chosen name or Steam persona: the privacy note promises no Steam names.
	var h := _history([_series("s:k", T0), _rec("c:a", T0 + 1)])
	var sh := RunHistory.shared(h)
	assert_str(String(sh["runs"][0]["opp"])).is_equal(RunHistory.OPPONENT)
	assert_bool(JSON.stringify(sh).contains("Mira")).is_false()
	assert_str(String(sh["runs"][1]["boss"])).is_equal("The Lich")      # game content stays
	assert_str(String(h["runs"][0]["opp"])).is_equal("Mira")             # the local record keeps the name


func test_this_computers_named_record_wins_over_the_clouds_anonymous_copy() -> void:
	var mine := _history([_series("s:k", T0)])
	var cloud := RunHistory.sanitize(RunHistory.shared(mine))
	for m in [RunHistory.merge(mine, cloud), RunHistory.merge(cloud, mine)]:
		assert_str(String(m["runs"][0]["opp"])).is_equal("Mira")
		assert_str(String(m["runs"][0]["title"])).is_equal("vs Mira")
	assert_str(RunHistory.signature(cloud)).is_equal(RunHistory.signature(mine))   # in sync: nothing to push


# ------------------------------------------------------------------ hostile cloud copies

func test_a_hostile_cloud_copy_is_typed_bounded_and_stripped() -> void:
	var junk: Array = []
	for i in 5000:
		junk.append(_rec("c:j%05d" % i, T0 + i))
	junk.append({"id": 7, "kind": "campaign", "result": "victory"})
	junk.append({"id": "c:bad", "kind": "hack", "result": "victory"})
	junk.append("not a record")
	var big := _rec("c:big", T0 + 9999)
	big["deck"] = range(5000)
	big["title"] = "x".repeat(10000)
	junk.append(big)
	var cloud := HistorySync.decode_doc(_raw_doc({"version": 1, "runs": junk, "open": {"sv": {"secs": 5}},
		"account": OTHER}, 3, "v3"))
	assert_int(int(cloud["_rev"])).is_equal(3)
	var rows: Array = cloud["runs"]
	assert_int(rows.size()).is_less_equal(RunHistory.MAX_RUNS)
	for r in rows:
		assert_int((r["deck"] as Array).size()).is_less_equal(RunHistory.MAX_DECK)
		assert_int(String(r["title"]).length()).is_less_equal(60)
	assert_dict(cloud["open"]).is_empty()
	assert_str(String(cloud["account"])).is_equal("")


func test_unreadable_cloud_copies_decode_to_nothing() -> void:
	assert_dict(HistorySync.decode_doc(null)).is_empty()
	assert_dict(HistorySync.decode_doc({"fields": "x"})).is_empty()
	assert_dict(HistorySync.decode_doc({"fields": {"enc": {"stringValue": "gzip64"}, "body": {"stringValue": "!!"}}})).is_empty()
	assert_dict(HistorySync.decode_doc(_raw_doc([1, 2, 3], 1, "v"))).is_not_empty()   # a body of junk rows: no records
	assert_array(HistorySync.decode_doc(_raw_doc([1, 2, 3], 1, "v"))["runs"]).is_empty()


func test_a_malformed_cloud_copy_is_never_merged_or_overwritten() -> void:
	_local([_rec("c:mine", T0)])
	net.reply_signup("uid_a")
	net.reply(200, {})
	net.reply(200, {"fields": {"enc": {"stringValue": "gzip64"}, "body": {"stringValue": "not base64 at all!"}}})
	var s := _sync()
	_run(s, 4)
	assert_array(_ids(RunHistory.runs())).is_equal(["c:mine"])
	assert_int(_commits().size()).is_equal(1)          # the link only


func test_oversized_histories_are_trimmed_oldest_first_to_fit_the_cap() -> void:
	var rows: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in RunHistory.MAX_RUNS:
		var r := _rec("c:%03d" % i, T0 + i)
		var deck: Array = []
		var ups: Array = []
		for j in RunHistory.MAX_DECK:
			deck.append(rng.randi_range(1, 999999))
			ups.append(["k%d" % rng.randi(), "k%d" % rng.randi(), "k%d" % rng.randi(), "k%d" % rng.randi()])
		r["deck"] = deck
		r["upgrades"] = ups
		rows.append(r)
	var pack := HistorySync.fit(_history(rows))
	assert_int(String(pack["body"]).length()).is_less_equal(HistorySync.MAX_BODY)
	var kept: Array = pack["shared"]["runs"]
	assert_int(kept.size()).is_less(RunHistory.MAX_RUNS)
	assert_int(int(kept[-1]["t"])).is_equal(T0 + RunHistory.MAX_RUNS - 1)   # the newest survive


# ------------------------------------------------------------------ the protocol

func test_first_sync_links_reads_and_creates_the_cloud_copy() -> void:
	_local([_rec("c:a", T0), _series("s:sv1", T0 + 5)])
	RunHistory.note_time("sv_open", 40)                   # an open series: this computer's only
	net.reply_signup("uid_a")
	net.reply(200, {"writeResults": [{}]})                # link
	net.reply(404, {"error": {"status": "NOT_FOUND"}})    # no cloud copy yet
	net.reply(200, _commit_ok("2026-12-10T10:00:00.000001Z"))
	var s := _sync()
	_run(s)
	assert_int(net.requests.size()).is_equal(4)
	var link: Dictionary = _body(net.requests[1])["writes"][0]
	assert_str(String(link["update"]["name"])).ends_with("/stats_links/uid_a")
	assert_str(String(net.requests[2]["method"])).is_equal("GET")
	assert_str(String(net.requests[2]["url"])).ends_with("/player_history/" + HASH)
	var push: Dictionary = _body(net.requests[3])["writes"][0]
	assert_str(String(push["update"]["name"])).ends_with("/player_history/" + HASH)
	assert_dict(push["currentDocument"]).is_equal({"exists": false})
	var f: Dictionary = push["update"]["fields"]
	assert_array(f.keys()).contains_exactly_in_any_order(["schema_version", "steam_hash", "uid", "rev", "enc", "raw_len", "body"])
	assert_str(String(f["rev"]["integerValue"])).is_equal("1")
	assert_str(String(f["steam_hash"]["stringValue"])).is_equal(HASH)
	assert_str(String(f["uid"]["stringValue"])).is_equal("uid_a")
	var back = JSON.parse_string(StatsSync.decode_body("gzip64", String(f["body"]["stringValue"])))
	assert_array(back.keys()).contains_exactly_in_any_order(["version", "runs"])   # no open series, no account
	assert_array(_ids(back["runs"])).is_equal(["c:a", "s:sv1"])
	assert_str(s.state).is_equal("synced")
	assert_str(String(RunHistory.load_data()["account"])).is_equal(HASH)


func test_the_statistics_document_is_never_touched() -> void:
	_local([_rec("c:a", T0)])
	net.reply_signup("uid_a")
	net.reply(200, {})
	net.reply(404, {})
	net.reply(200, _commit_ok("v1"))
	_run(_sync())
	for r in net.requests:
		assert_bool(String(r["url"]).contains("player_stats")).is_false()
		assert_bool(String(r.get("body", "")).contains("player_stats")).is_false()


func test_second_computer_reads_the_cloud_copy_and_merges_it_in() -> void:
	_local([_rec("c:b_here", T0 + 10)])
	net.reply_signup("uid_b")
	net.reply(200, {})
	net.reply(200, _doc(_history([_rec("c:a1", T0), _series("s:a2", T0 + 20)]), 5, "2026-12-10T09:00:00Z"))
	net.reply(200, _commit_ok("2026-12-10T10:00:00Z"))
	_run(_sync())
	assert_array(_ids(RunHistory.runs())).is_equal(["s:a2", "c:b_here", "c:a1"])   # newest first
	var push: Dictionary = _body(net.requests[3])["writes"][0]
	assert_dict(push["currentDocument"]).is_equal({"updateTime": "2026-12-10T09:00:00Z"})
	assert_str(String(push["update"]["fields"]["rev"]["integerValue"])).is_equal("6")
	assert_array(_pushed_runs(net.requests[3]).map(func(r): return r["id"])).is_equal(["c:a1", "c:b_here", "s:a2"])
	assert_str(String(RunHistory.find("s:a2")["opp"])).is_equal(RunHistory.OPPONENT)   # recorded elsewhere: unnamed


func test_a_computer_with_nothing_new_adopts_the_cloud_copy_and_writes_nothing() -> void:
	net.reply_signup("uid_b")
	net.reply(200, {})
	net.reply(200, _doc(_history([_rec("c:a1", T0)]), 2, "t2"))
	var s := _sync()
	_run(s)
	assert_int(net.requests.size()).is_equal(3)           # sign-up, link, read: no write
	assert_array(_ids(RunHistory.runs())).is_equal(["c:a1"])
	assert_str(s.state).is_equal("synced")
	# Syncing again changes nothing (idempotent).
	var before := RunHistory.load_data().duplicate(true)
	_run(s)
	assert_int(net.requests.size()).is_equal(3)
	assert_str(RunHistory.signature(RunHistory.load_data())).is_equal(RunHistory.signature(before))


func test_a_new_record_is_pushed_once_after_the_debounce_and_open_series_are_not() -> void:
	net.reply_signup("uid_a")
	net.reply(200, {})
	net.reply(404, {})
	var s := _sync()
	_run(s)
	assert_int(_commits().size()).is_equal(1)            # the link; nothing to write yet
	RunHistory.note_time("sv_open", 30)                  # local only: no write
	_run(s)
	assert_int(_commits().size()).is_equal(1)
	RunHistory.add(_rec("c:new", T0))
	net.reply(200, _commit_ok("v1"))
	s.tick()
	assert_int(_commits().size()).is_equal(1)            # debounced
	_run(s, 8)
	assert_int(_commits().size()).is_equal(2)
	_run(s, 8)
	assert_int(_commits().size()).is_equal(2)            # written once
	assert_array(_ids(_pushed_runs(_commits()[1]))).is_equal(["c:new"])


func test_a_lost_race_rereads_merges_and_writes_both_sides() -> void:
	_local([_rec("c:mine", T0 + 1)])
	net.reply_signup("uid_a")
	net.reply(200, {})
	net.reply(200, _doc(_history([_rec("c:c1", T0)]), 1, "v1"))
	net.reply(400, {"error": {"status": "FAILED_PRECONDITION", "message": "the stored version does not match"}})
	net.reply(200, _doc(_history([_rec("c:c1", T0), _rec("c:c9", T0 + 2)]), 2, "v2"))
	net.reply(200, _commit_ok("v3"))
	var s := _sync()
	_run(s, 20)
	assert_int(s.stats["conflicts"]).is_equal(1)
	var last: Dictionary = _body(net.requests[-1])["writes"][0]
	assert_dict(last["currentDocument"]).is_equal({"updateTime": "v2"})
	assert_str(String(last["update"]["fields"]["rev"]["integerValue"])).is_equal("3")
	assert_array(_ids(_pushed_runs(net.requests[-1]))).is_equal(["c:c1", "c:mine", "c:c9"])
	assert_int(RunHistory.runs().size()).is_equal(3)


func test_offline_backs_off_and_keeps_the_local_records() -> void:
	_local([_rec("c:mine", T0)])
	net.reply_signup("uid_a")
	net.offline()
	var s := _sync()
	_run(s, 3)
	assert_str(s.state).is_equal("pending")
	assert_int(s.next_try_ms).is_greater(now[0])
	var n := net.requests.size()
	_run(s, 1)
	assert_int(net.requests.size()).is_equal(n)          # backing off: nothing sent
	assert_array(_ids(RunHistory.runs())).is_equal(["c:mine"])
	# Back online: the records written offline reach the cloud.
	RunHistory.add(_rec("c:offline", T0 + 1))
	net.reply(200, {})
	net.reply(404, {})
	net.reply(200, _commit_ok("v1"))
	now[0] = s.next_try_ms
	_run(s, 12)
	assert_array(_ids(_pushed_runs(_commits()[-1]))).is_equal(["c:mine", "c:offline"])
	assert_str(s.state).is_equal("synced")


func test_repeated_refusals_stop_the_cloud_copy_for_this_run() -> void:
	net.reply_signup("uid_a")
	for i in 3:
		net.reply(403, {"error": {"status": "PERMISSION_DENIED"}})
	var s := _sync()
	for i in 3:
		_run(s, 2)
		now[0] += 100_000
	_run(s, 4)
	assert_bool(s.enabled).is_false()
	assert_str(s.state).is_equal("error")
	assert_int(net.requests.size()).is_equal(4)          # sign-up and three link attempts, no loop


func test_rules_not_deployed_yet_cost_three_requests_and_keep_the_local_history() -> void:
	# Until the owner deploys the rules with player_history, every read of it is refused (403).
	_local([_rec("c:mine", T0)])
	net.reply_signup("uid_a")
	net.reply(200, {})                                    # the link is allowed (existing rule)
	for i in 3:
		net.reply(403, {"error": {"status": "PERMISSION_DENIED"}})
		net.reply(200, {})                                # a 403 on the read re-claims the link once
	var s := _sync()
	for i in 6:
		_run(s, 3)
		now[0] += 100_000
	assert_bool(s.enabled).is_false()
	assert_array(_ids(RunHistory.runs())).is_equal(["c:mine"])
	assert_int(net.requests.filter(func(r): return String(r["url"]).contains("player_history")).size()).is_equal(3)


func test_sharing_off_sends_nothing() -> void:
	_local([_rec("c:mine", T0)])
	var s := _sync()
	s.enabled = false
	_run(s)
	assert_array(net.requests).is_empty()


func test_a_link_made_by_the_statistics_sync_is_reused() -> void:
	# StatsSync and HistorySync share the link file: one link write per uid and hash, whichever made it.
	var cf := ConfigFile.new()
	cf.set_value("sync", "linked_hash", HASH)
	cf.set_value("sync", "linked_uid", "uid_a")
	cf.save(ROOT.path_join("stats_sync.cfg"))
	net.reply_signup("uid_a")
	net.reply(404, {})
	var s := _sync()
	_run(s)
	assert_int(_commits().size()).is_equal(0)
	assert_bool(s.pulled).is_true()


# ------------------------------------------------------------------ local file and accounts

func test_an_older_history_file_is_adopted_by_the_first_account() -> void:
	# 0.8.19 files have no account; the first Steam account to sync owns them (nothing is lost).
	var f := FileAccess.open(RunHistory.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "runs": [_rec("c:old", T0)], "open": {}}))
	f.close()
	RunHistory.forget()
	RunHistory.use_account(HASH)
	assert_str(String(RunHistory.load_data()["account"])).is_equal(HASH)
	assert_array(_ids(RunHistory.runs())).is_equal(["c:old"])
	RunHistory.forget()
	assert_str(String(RunHistory.load_data()["account"])).is_equal(HASH)   # saved


func test_two_steam_accounts_on_one_computer_never_mix_their_histories() -> void:
	RunHistory.use_account(HASH)
	_local([_rec("c:first", T0)])
	RunHistory.use_account(OTHER)
	assert_array(RunHistory.runs()).is_empty()
	_local([_rec("c:second", T0 + 1)])
	RunHistory.use_account(HASH)
	assert_array(_ids(RunHistory.runs())).is_equal(["c:first"])
	RunHistory.use_account(OTHER)
	assert_array(_ids(RunHistory.runs())).is_equal(["c:second"])


# ------------------------------------------------------------------ service wiring

func _config() -> TelemetryConfig:
	var c := TelemetryConfig.new()
	c.environment = "test"
	c.target = "emulator"
	c.project_id = "p"
	c.api_key = "k"
	c.steam_hash_salt = "salt"
	return c


## The service tests stand in for a player's install: scratch files, not the TEST paths (never synced).
func _as_player_install() -> void:
	PlayerStats.PATH = ROOT.path_join("player_stats.json")
	PlayerStats.forget()


func test_the_service_starts_the_history_sync_with_steam_and_sharing() -> void:
	_as_player_install()
	Telemetry.steam_id_provider = func() -> int: return 76561198000000042
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(_config(), TelemetryFakeTransport.new())
	assert_object(t.history_sync).is_not_null()
	assert_str(t.history_sync.steam_hash).is_equal(t.steam_hash)
	Telemetry.instance = t
	Telemetry.set_share_enabled(false)
	assert_bool(t.history_sync.enabled).is_false()
	Telemetry.set_share_enabled(true)
	assert_bool(t.history_sync.enabled).is_true()
	Telemetry.instance = null


func test_without_steam_the_history_stays_local_until_steam_comes_up() -> void:
	_as_player_install()
	var steam := [0]
	Telemetry.steam_id_provider = func() -> int: return steam[0]
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(_config(), TelemetryFakeTransport.new())
	assert_object(t.history_sync).is_null()
	steam[0] = 76561198000000042
	t._process(1.1)
	assert_object(t.history_sync).is_not_null()


func test_the_test_history_file_is_never_synced() -> void:
	_as_player_install()
	RunHistory.PATH = RunHistory.TEST_PATH
	Telemetry.steam_id_provider = func() -> int: return 76561198000000042
	var cfg := _config()
	cfg.target = "live"
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(cfg, TelemetryFakeTransport.new())
	assert_object(t.history_sync).is_null()
	t._process(1.1)
	assert_object(t.history_sync).is_null()


func test_the_kill_switch_turns_off_only_the_history_copy() -> void:
	_as_player_install()
	Telemetry.steam_id_provider = func() -> int: return 76561198000000042
	var cfg := _config()
	cfg.apply_dict({"firebase": {"project_id": "p", "api_key": "k"}, "steam_hash_salt": "salt",
		"history_sync": {"enabled": false}})
	cfg.environment = "test"
	cfg.target = "emulator"
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(cfg, TelemetryFakeTransport.new())
	assert_object(t.history_sync).is_null()
	assert_object(t.stats_sync).is_not_null()
