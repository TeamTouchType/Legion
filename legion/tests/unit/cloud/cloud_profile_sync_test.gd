extends GdUnitTestSuite
## Cloud profiles (docs/cloud-profiles.md) against a scripted transport (no network): the document shape,
## the pull-before-push rule, restore on a new install, keep-local-and-push, the merge of decks saved during
## the pull, an unreadable local decks file, the debounce, offline backoff, refusals, a newer cloud schema,
## and dev / test isolation. Deterministic: injected clock, seeded jitter, scratch files only.

const ROOT := "user://test_cloud_profile"
const BASE := "http://127.0.0.1:8180/v1/projects/p/databases/(default)/documents"
const UID := "uid_test"
const COLL := "dev_player_profiles"

var now: Array = [1_700_000_000_000]
var net: TelemetryFakeTransport
var auth: TelemetryAuth
var saved_decks_path: String
var saved_profile_override: String
var saved_custom_override: String
var saved_dir: String
var saved_settings: String


func before_test() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT)
	saved_decks_path = DeckStore.PATH
	saved_profile_override = PlayerProfile.path_override
	saved_custom_override = Customisation.path_override
	saved_dir = Telemetry.DIR
	saved_settings = Telemetry.SETTINGS_PATH
	# Every store this suite touches points at the scratch folder (Customisation follows DeckStore.PATH
	# otherwise, so it is pinned too).
	DeckStore.PATH = ROOT.path_join("decks.json")
	PlayerProfile.path_override = ROOT.path_join("ui_settings.cfg")
	Customisation.path_override = ROOT.path_join("ui_customise.cfg")
	CardCollection.PATH = ROOT.path_join("card_collection.json")   # card collection (10 Dec 2026)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	net = TelemetryFakeTransport.new()
	auth = TelemetryAuth.new(net, "http://a/signup", "http://a/token", ROOT.path_join("cred.cfg"))
	auth.now_ms = func() -> int: return now[0]


func after_test() -> void:
	DeckStore.PATH = saved_decks_path
	PlayerProfile.path_override = saved_profile_override
	Customisation.path_override = saved_custom_override
	Telemetry.DIR = saved_dir
	Telemetry.SETTINGS_PATH = saved_settings
	Telemetry.instance = null
	CardCollection.PATH = CardCollection.TEST_PATH
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	_wipe(ROOT)


func _wipe(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	for d in da.get_directories():
		_wipe(path.path_join(d))
	for f in da.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _cp(coll: String = COLL, env: String = "dev") -> CloudProfile:
	var c := CloudProfile.new(net, auth, BASE, coll, env, "0.8.13-test")
	c.now_ms = func() -> int: return now[0]
	c.rng.seed = 1
	c.debounce_ms = 5000
	return c


## Ticks once a second (advancing the clock) `n` times.
func _run(c: CloudProfile, n: int = 3) -> void:
	for i in n:
		c.tick()
		now[0] += 1000


func _commits() -> Array:
	return net.requests.filter(func(r): return String(r["url"]).ends_with(":commit"))


func _fields(req: Dictionary) -> Dictionary:
	return JSON.parse_string(String(req["body"]))["writes"][0]["update"]["fields"]


func _deck(name: String, cards: Array, created: int = 1) -> Dictionary:
	return {"name": name, "cards": cards, "description": "", "created": created}


## A Firestore REST document as the server returns it for `state`.
func _doc(state: Dictionary, schema: int = 1) -> Dictionary:
	var c := _cp()
	var f := c.build_fields(state, UID)
	f["schema"] = {"integerValue": str(schema)}
	f["updated_at"] = {"timestampValue": "2026-12-09T10:00:00Z"}
	return {"name": "projects/p/databases/(default)/documents/%s/%s" % [COLL, UID], "fields": f,
		"updateTime": "2026-12-09T10:00:00.000001Z"}


func _cloud_state() -> Dictionary:
	return {"profile": {"has": true, "name": "Ava", "icon": "card:16"},
		"decks": {"has": true, "list": [_deck("Cloud A", [1, 2, 3], 10), _deck("Cloud B", [4, 5], 11)]}}


# ------------------------------------------------------------------ payload shape

## A card icon is kept only once mastery unlocks it (owner, 14 Dec 2026: the default portraits are gone): unlocks card
## `id`'s icon in this suite's own collection file.
func _unlock_icon(id: int) -> void:
	var st := CardCollection.snapshot()
	st["mastery"][str(id)] = {"plays": 3, "wins": 0}
	var f := FileAccess.open(CardCollection.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()
	CardCollection.reset_cache()
	CardCollection.revision += 1


func test_push_sends_the_full_versioned_document_and_no_personal_data_in_urls() -> void:
	_unlock_icon(16)
	PlayerProfile.save("Mira", "card:16")
	DeckStore.save_deck("Spirit Bomb", [1, 2, 2, 3], "Burn plan")
	var c := _cp()
	c.steam_hash_provider = func() -> String: return "0123456789abcdef0123456789abcdef"
	net.reply_signup(UID)
	net.reply(404, {"error": {"code": 404, "status": "NOT_FOUND"}})
	net.reply(200, {"writeResults": [{"updateTime": "t1"}]})
	_run(c, 2)
	assert_array(net.paths()).is_equal(["signup", UID, "documents:commit"])
	assert_str(String(net.requests[1]["method"])).is_equal("GET")
	assert_str(String(net.requests[1]["url"])).is_equal("%s/%s/%s" % [BASE, COLL, UID])
	for r in net.requests:
		assert_str(String(r["url"])).not_contains("Mira").not_contains("Spirit")
	var body: Dictionary = JSON.parse_string(String(net.requests[2]["body"]))
	var w: Dictionary = body["writes"][0]
	assert_str(String(w["update"]["name"])).is_equal("projects/p/databases/(default)/documents/%s/%s" % [COLL, UID])
	assert_bool(w.has("currentDocument")).is_false()
	assert_array(w["updateTransforms"]).is_equal([{"fieldPath": "updated_at", "setToServerValue": "REQUEST_TIME"}])
	var f: Dictionary = w["update"]["fields"]
	var keys := f.keys()
	keys.append("updated_at")
	keys.sort()
	# The required fields, plus the card collection's (the icon's unlock is a collection; no gems are backed up here).
	var want: Array = CloudProfile.FIELDS.duplicate() + ["collection_enc", "collection"]
	want.sort()
	assert_array(keys).is_equal(want)
	assert_str(f["schema"]["integerValue"]).is_equal("1")
	assert_str(f["uid"]["stringValue"]).is_equal(UID)
	assert_str(f["env"]["stringValue"]).is_equal("dev")
	assert_str(f["display_name"]["stringValue"]).is_equal("Mira")
	assert_str(f["icon"]["stringValue"]).is_equal("card:16")
	assert_bool(f["has_profile"]["booleanValue"]).is_true()
	assert_str(f["steam_hash"]["stringValue"]).is_equal("0123456789abcdef0123456789abcdef")
	assert_str(f["steam_link"]["stringValue"]).is_equal("unverified")
	assert_bool(f["has_decks"]["booleanValue"]).is_true()
	assert_str(f["deck_count"]["integerValue"]).is_equal("1")
	assert_str(f["decks_enc"]["stringValue"]).is_equal("json")
	var decks: Array = JSON.parse_string(f["decks"]["stringValue"])
	assert_str(String(decks[0]["name"])).is_equal("Spirit Bomb")
	assert_array((decks[0]["cards"] as Array).map(func(i): return int(i))).is_equal([1, 2, 2, 3])
	assert_str(String(decks[0]["description"])).is_equal("Burn plan")
	assert_int(c.stats["pushes"]).is_equal(1)


func test_default_name_is_never_uploaded_and_no_steam_means_no_hash() -> void:
	PlayerProfile.save("", "")
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	var f := _fields(_commits()[0])
	assert_str(f["display_name"]["stringValue"]).is_equal("")
	assert_str(f["steam_hash"]["stringValue"]).is_equal("")
	assert_str(f["steam_link"]["stringValue"]).is_equal("none")
	assert_bool(f["has_decks"]["booleanValue"]).is_false()
	assert_str(f["decks"]["stringValue"]).is_equal("[]")


func test_large_deck_lists_switch_to_gzip_and_decode_back() -> void:
	var list: Array = []
	for i in 900:
		list.append(_deck("Deck %d" % i, range(99), i + 1))
	list[0]["description"] = "x".repeat(280)
	var enc := CloudProfile.encode_decks(CloudProfile.canonical_decks(list))
	assert_str(String(enc["enc"])).is_equal("gzip64")
	assert_int(String(enc["body"]).length()).is_less_equal(CloudProfile.MAX_BODY)
	var st := {"profile": {"has": false, "name": "", "icon": ""}, "decks": {"has": true, "list": CloudProfile.canonical_decks(list)}}
	var back := CloudProfile.decode_doc(_doc(st))
	assert_int((back["decks"]["list"] as Array).size()).is_equal(900)
	assert_str(CloudProfile.state_sig({"profile": back["profile"], "decks": back["decks"]})).is_equal(CloudProfile.state_sig(st))


func test_cloud_values_are_sanitised_field_by_field() -> void:
	var raw := [{"name": "A", "cards": [1, "x", -4, 2.0, 999999], "description": 7, "created": "soon"},
		{"name": ""}, "junk", {"name": "B", "cards": "nope"}, {"name": "A", "cards": [3]}]
	var out := CloudProfile.canonical_decks(raw)
	assert_array(out.map(func(e): return e["name"])).is_equal(["B", "A"])
	assert_array(out[1]["cards"]).is_equal([3])
	assert_array(out[0]["cards"]).is_equal([])
	assert_str(CloudProfile.clean_icon("http://evil")).is_equal("")
	assert_str(CloudProfile.clean_icon("card:20")).is_equal("card:20")
	assert_str(CloudProfile.clean_name("[b]Ava[/b]" + "x".repeat(40))).has_length(PlayerProfile.NAME_MAX)


# ------------------------------------------------------------------ restore and keep-local rules

func test_new_install_restores_profile_and_decks_from_the_cloud_without_writing_back() -> void:
	var c := _cp()
	var got: Array = []
	c.restored_cb = func(parts: Array) -> void: got.append_array(parts)
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state()))
	_run(c, 8)
	assert_array(got).is_equal(["profile", "decks"])
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.custom_name()).is_equal("Ava")
	assert_array(DeckStore.list().map(func(e): return e["name"])).is_equal(["Cloud A", "Cloud B"])
	assert_array(DeckStore.list()[0]["cards"]).is_equal([1, 2, 3])
	assert_int(int(DeckStore.list()[1]["created"])).is_equal(11)
	assert_array(_commits()).is_empty()        # local now equals the cloud: nothing to send


func test_existing_local_data_is_kept_and_pushed_over_the_cloud_copy() -> void:
	PlayerProfile.save("Local", "card:30")
	DeckStore.save_deck("Mine", [7, 8])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state()))
	net.reply(200, {})
	_run(c, 3)
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.custom_name()).is_equal("Local")
	assert_array(DeckStore.list().map(func(e): return e["name"])).is_equal(["Mine"])
	var f := _fields(_commits()[0])
	assert_str(f["display_name"]["stringValue"]).is_equal("Local")
	assert_array((JSON.parse_string(f["decks"]["stringValue"]) as Array).map(func(e): return e["name"])).is_equal(["Mine"])


func test_deleting_every_deck_is_not_undone_by_the_cloud() -> void:
	DeckStore.save_deck("Gone", [1])
	DeckStore.delete_deck("Gone")              # decks.json exists and is empty
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state()))
	net.reply(200, {})
	_run(c, 3)
	assert_array(DeckStore.list()).is_empty()
	var f := _fields(_commits()[0])
	assert_bool(f["has_decks"]["booleanValue"]).is_true()
	assert_str(f["decks"]["stringValue"]).is_equal("[]")


func test_decks_saved_before_the_pull_answers_are_merged_with_the_cloud_decks() -> void:
	var c := _cp()                             # boot: no decks file
	net.reply_signup(UID)
	c.tick()                                   # the GET is held (slow network)
	assert_int(net.held.size()).is_equal(1)
	DeckStore.save_deck("Cloud B", [9, 9])     # same name as a cloud deck: the local one wins
	DeckStore.save_deck("Fresh", [6])
	var pending: Array = net.held.pop_front()
	pending[1].call({"network_ok": true, "status": 200, "body": JSON.stringify(_doc(_cloud_state())), "error": ""})
	var names := DeckStore.list().map(func(e): return e["name"])
	assert_array(names).is_equal(["Cloud A", "Cloud B", "Fresh"])
	assert_array(DeckStore.list()[1]["cards"]).is_equal([9, 9])
	assert_int(c.stats["merged_decks"]).is_equal(1)
	net.reply(200, {})
	_run(c, 2)
	var pushed: Array = JSON.parse_string(_fields(_commits()[0])["decks"]["stringValue"])
	assert_array(pushed.map(func(e): return e["name"])).is_equal(["Cloud A", "Cloud B", "Fresh"])


func test_an_unreadable_local_decks_file_is_set_aside_and_restored() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state()))
	_run(c, 3)
	assert_bool(FileAccess.file_exists(DeckStore.PATH + ".corrupt")).is_true()
	assert_array(DeckStore.list().map(func(e): return e["name"])).is_equal(["Cloud A", "Cloud B"])


func test_an_unreadable_local_decks_file_never_wipes_the_backup() -> void:
	PlayerProfile.save("Ava", "card:16")
	var st := CloudProfile.local_state(_cloud_state())
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	st = CloudProfile.local_state(_cloud_state())
	assert_bool(st["decks"]["has"]).is_true()
	assert_int((st["decks"]["list"] as Array).size()).is_equal(2)


func test_a_cloud_copy_from_a_newer_schema_is_never_overwritten_or_restored() -> void:
	DeckStore.save_deck("Mine", [1])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state(), 2))
	_run(c, 10)
	assert_bool(c.enabled).is_false()
	assert_array(_commits()).is_empty()
	assert_array(DeckStore.list().map(func(e): return e["name"])).is_equal(["Mine"])


func test_nothing_saved_and_nothing_in_the_cloud_writes_nothing() -> void:
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	_run(c, 10)
	assert_array(_commits()).is_empty()
	assert_int(c.stats["pulls"]).is_equal(1)


# ------------------------------------------------------------------ the gem total (9 Dec 2026, batch 4)

func _with_gems(n: int) -> Dictionary:
	var st := _cloud_state()
	st["gems"] = {"has": true, "n": n}
	return st


func test_the_gem_total_round_trips_through_the_document() -> void:
	GemBank.add(316)
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	var f := _fields(_commits()[0])
	assert_str(String(f["gems"]["integerValue"])).is_equal("316")
	var back := CloudProfile.decode_doc(_doc(_with_gems(316)))
	assert_dict(back["gems"]).is_equal({"has": true, "n": 316, "spent": 0})   # card collection: + gems spent


func test_no_gem_total_saved_writes_no_gems_field_and_older_documents_read_as_none() -> void:
	PlayerProfile.save("Mira", "")
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_cloud_state()))     # a document written before gems: no "gems" field
	net.reply(200, {})
	_run(c, 3)
	assert_bool(_fields(_commits()[0]).has("gems")).is_false()
	assert_bool(GemBank.has_saved()).is_false()
	assert_dict(CloudProfile.decode_doc(_doc(_cloud_state()))["gems"]).is_equal({"has": false, "n": 0, "spent": 0})


func test_a_new_install_restores_the_gem_total_without_writing_back() -> void:
	var c := _cp()
	var got: Array = []
	c.restored_cb = func(parts: Array) -> void: got.append_array(parts)
	net.reply_signup(UID)
	net.reply(200, _doc(_with_gems(480)))
	_run(c, 8)
	assert_array(got).contains(["gems"])
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(480)
	assert_array(_commits()).is_empty()


func test_a_larger_cloud_gem_total_is_kept() -> void:
	GemBank.add(100)
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_with_gems(480)))
	net.reply(200, {})
	_run(c, 8)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(480)
	assert_int(c.stats["restored_gems"]).is_equal(1)


func test_a_larger_local_gem_total_is_kept_and_pushed() -> void:
	GemBank.add(900)
	var c := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_with_gems(480)))
	net.reply(200, {})
	_run(c, 3)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(900)
	assert_str(String(_fields(_commits()[0])["gems"]["integerValue"])).is_equal("900")
	assert_int(c.stats["restored_gems"]).is_equal(0)


func test_earning_gems_pushes_after_the_debounce() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	assert_int(_commits().size()).is_equal(1)
	GemBank.add_once("series:abc:0", 240)
	net.reply(200, {})
	_run(c, 7)
	assert_int(_commits().size()).is_equal(2)
	assert_str(String(_fields(_commits()[1])["gems"]["integerValue"])).is_equal("240")


func test_cloud_gem_totals_are_sanitised() -> void:
	assert_int(CloudProfile.clean_gems("-5")).is_equal(0)
	assert_int(CloudProfile.clean_gems("abc")).is_equal(0)
	assert_int(CloudProfile.clean_gems("99999999999")).is_equal(CloudProfile.GEMS_MAX)
	assert_int(CloudProfile.clean_gems(316)).is_equal(316)
	assert_int(CloudProfile.clean_gems(null)).is_equal(0)


# ------------------------------------------------------------------ debounce and queue

func test_saves_are_debounced_into_one_write_after_the_last_change() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	assert_int(_commits().size()).is_equal(1)
	DeckStore.save_deck("Two", [2])
	_run(c, 3)                                 # 3 s: still inside the 5 s debounce
	DeckStore.save_deck("Three", [3])          # restarts the debounce
	_run(c, 4)
	assert_int(_commits().size()).is_equal(1)
	net.reply(200, {})
	_run(c, 3)
	assert_int(_commits().size()).is_equal(2)
	var names := (JSON.parse_string(_fields(_commits()[1])["decks"]["stringValue"]) as Array).map(func(e): return e["name"])
	assert_array(names).is_equal(["One", "Two", "Three"])
	_run(c, 20)
	assert_int(_commits().size()).is_equal(2)  # in sync: idle ticks send nothing
	PlayerProfile.save("Renamed", "")
	net.reply(200, {})
	_run(c, 7)
	assert_int(_commits().size()).is_equal(3)
	assert_str(_fields(_commits()[2])["display_name"]["stringValue"]).is_equal("Renamed")


func test_a_save_that_changes_nothing_sends_nothing() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	DeckStore.save_deck("One", [1])            # same content, new write
	_run(c, 10)
	assert_int(_commits().size()).is_equal(1)


func test_no_write_happens_before_the_cloud_copy_was_read() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	for i in 6:
		net.offline()
	_run(c, 60)
	assert_array(_commits()).is_empty()
	assert_bool(c.pulled).is_false()


# ------------------------------------------------------------------ offline, refusals, sharing

func test_offline_backs_off_without_blocking_then_sends_when_back() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.offline()                              # sign-up fails: offline
	c.tick()
	assert_bool(c.busy).is_false()
	assert_int(c.next_try_ms).is_greater(now[0])
	var sent := net.requests.size()
	c.tick()
	assert_int(net.requests.size()).is_equal(sent)   # waiting out the backoff: nothing sent
	now[0] = c.next_try_ms
	net.reply_signup(UID)
	net.offline()                              # GET fails
	c.tick()
	assert_int(c.failures).is_equal(2)
	now[0] = c.next_try_ms
	net.reply(404)
	net.reply(200, {})
	_run(c, 2)
	assert_int(_commits().size()).is_equal(1)
	assert_int(c.failures).is_equal(0)


func test_a_hung_request_never_blocks_the_tick() -> void:
	var c := _cp()
	net.reply_signup(UID)
	c.tick()                                   # GET held forever
	for i in 30:
		c.tick()
		now[0] += 1000
	assert_bool(c.busy).is_true()
	assert_int(net.requests.size()).is_equal(2)


func test_server_errors_back_off_and_retry_the_same_write() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(503)
	_run(c, 2)
	assert_int(_commits().size()).is_equal(1)
	assert_int(c.stats["transient"]).is_equal(1)
	now[0] = c.next_try_ms
	net.reply(200, {})
	c.tick()
	assert_int(_commits().size()).is_equal(2)
	assert_str(_fields(_commits()[1])["decks"]["stringValue"]).is_equal(_fields(_commits()[0])["decks"]["stringValue"])


func test_three_refusals_stop_the_cloud_copy_for_this_run() -> void:
	DeckStore.save_deck("One", [1])
	var c := _cp()
	net.reply_signup(UID)
	for i in 3:
		net.reply(403, {"error": {"status": "PERMISSION_DENIED"}})
	for i in 3:
		c.tick()
		now[0] = maxi(now[0] + 1000, c.next_try_ms)
	assert_bool(c.enabled).is_false()
	var sent := net.requests.size()
	_run(c, 30)
	assert_int(net.requests.size()).is_equal(sent)
	assert_int(c.stats["refused"]).is_equal(3)


func test_an_expired_token_is_refreshed_after_a_401() -> void:
	var c := _cp()
	net.reply_signup(UID)
	net.reply(401)
	c.tick()
	assert_str(auth.id_token()).is_equal("")
	now[0] = c.next_try_ms
	net.reply_refresh(UID)
	net.reply(404)
	c.tick()
	assert_array(net.paths()).is_equal(["signup", UID, "token", UID])
	assert_bool(c.pulled).is_true()


func test_disabled_sends_nothing_and_reset_reads_the_cloud_again() -> void:
	var c := _cp()
	c.enabled = false
	_run(c, 10)
	assert_array(net.requests).is_empty()
	c.reset()
	net.reply_signup(UID)
	net.reply(404)
	c.tick()
	assert_bool(c.pulled).is_true()


# ------------------------------------------------------------------ dev and test isolation

func test_each_environment_has_its_own_collection() -> void:
	var cfg := TelemetryConfig.new()
	for pair in [["playtest", "player_profiles"], ["production", "player_profiles"], ["dev", "dev_player_profiles"],
			["test", "test_player_profiles"]]:
		cfg.environment = pair[0]
		assert_str(cfg.profile_collection()).is_equal(pair[1])
	cfg.environment = "dev"
	cfg.cloud_profile["collection"] = "../users"
	assert_str(cfg.profile_collection()).is_equal("dev_player_profiles")


func test_shipped_config_enables_the_cloud_copy_with_the_players_collection() -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(TelemetryConfig.PATH))
	var cfg := TelemetryConfig.new()
	cfg.apply_dict(raw)
	assert_bool(bool(cfg.cloud_profile["enabled"])).is_true()
	assert_str(String(cfg.cloud_profile["collection"])).is_equal("player_profiles")
	cfg.environment = "playtest"
	assert_str(cfg.profile_collection()).is_equal("player_profiles")


func test_automated_runs_never_start_the_cloud_copy() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH       # what every GdUnit and -s run resolves to
	Telemetry.DIR = ROOT.path_join("telemetry")
	Telemetry.SETTINGS_PATH = ROOT.path_join("telemetry_settings.cfg")
	var c := TelemetryConfig.new()
	c.environment = "dev"
	c.target = "emulator"
	c.project_id = "p"
	c.api_key = "k"
	var fake := TelemetryFakeTransport.new()
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(c, fake)
	assert_object(t.cloud_profile).is_null()


func test_a_test_environment_resolves_to_no_network_target() -> void:
	var c := TelemetryConfig.resolve(PackedStringArray(), PackedStringArray(["-s", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]))
	assert_str(c.environment).is_equal("test")
	assert_str(c.target).is_equal("none")
	assert_bool(c.active()).is_false()


func test_a_dev_service_with_sharing_on_writes_only_to_the_dev_collection() -> void:
	Telemetry.DIR = ROOT.path_join("telemetry")
	Telemetry.SETTINGS_PATH = ROOT.path_join("telemetry_settings.cfg")
	DeckStore.save_deck("One", [1])
	var c := TelemetryConfig.new()
	c.environment = "dev"
	c.target = "emulator"
	c.project_id = "p"
	c.api_key = "k"
	var fake := TelemetryFakeTransport.new()
	var t: Telemetry = auto_free(Telemetry.new())
	t.setup(c, fake)
	Telemetry.instance = t
	assert_object(t.cloud_profile).is_not_null()
	assert_str(t.cloud_profile.collection).is_equal("dev_player_profiles")
	t.cloud_profile.now_ms = func() -> int: return now[0]
	fake.reply_signup(UID)
	fake.reply(404)
	fake.reply(200, {})
	t.cloud_profile.tick()
	t.cloud_profile.tick()
	var profile_reqs := fake.requests.filter(func(r): return (String(r["url"]) + String(r.get("body", ""))).contains("player_profiles"))
	assert_int(profile_reqs.size()).is_equal(2)
	for r in profile_reqs:
		assert_str(String(r["url"]) + String(r.get("body", ""))).contains("dev_player_profiles")
		assert_str(String(r["url"]) + String(r.get("body", ""))).not_contains("/player_profiles/")
	Telemetry.set_share_enabled(false)
	assert_bool(t.cloud_profile.enabled).is_false()
