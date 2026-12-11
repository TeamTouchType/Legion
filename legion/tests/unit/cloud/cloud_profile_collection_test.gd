extends GdUnitTestSuite
## Cloud profiles and the card collection (owner, 10 Dec 2026, design/card-collection.md) against a scripted transport:
## the collection rides in the document and merges both ways (copies by uid, larger mastery, newer border), spent gems
## never come back from an older backup, a refused push with the new fields falls back to the older shape, and hostile
## cloud copies are cleaned.

const ROOT := "user://test_cloud_profile_collection"
const BASE := "http://127.0.0.1:8180/v1/projects/p/databases/(default)/documents"
const UID := "uid_test"
const COLL := "dev_player_profiles"
const UNIT := 7
const FUSION := 59

var now: Array = [1_700_000_000_000]
var net: TelemetryFakeTransport
var auth: TelemetryAuth
var saved_decks_path: String
var saved_profile_override: String
var saved_custom_override: String


func before_test() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT)
	saved_decks_path = DeckStore.PATH
	saved_profile_override = PlayerProfile.path_override
	saved_custom_override = Customisation.path_override
	DeckStore.PATH = ROOT.path_join("decks.json")
	PlayerProfile.path_override = ROOT.path_join("ui_settings.cfg")
	Customisation.path_override = ROOT.path_join("ui_customise.cfg")
	CardCollection.PATH = ROOT.path_join("card_collection.json")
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


func _cp() -> CloudProfile:
	var c := CloudProfile.new(net, auth, BASE, COLL, "dev", "0.8.20-test")
	c.now_ms = func() -> int: return now[0]
	c.rng.seed = 1
	c.debounce_ms = 5000
	return c


func _run(c: CloudProfile, n: int = 3) -> void:
	for i in n:
		c.tick()
		now[0] += 1000


func _commits() -> Array:
	return net.requests.filter(func(r): return String(r["url"]).ends_with(":commit"))


func _fields(req: Dictionary) -> Dictionary:
	return JSON.parse_string(String(req["body"]))["writes"][0]["update"]["fields"]


func _doc(state: Dictionary) -> Dictionary:
	var f := _cp().build_fields(state, UID)
	f["updated_at"] = {"timestampValue": "2026-12-09T10:00:00Z"}
	return {"name": "projects/p/databases/(default)/documents/%s/%s" % [COLL, UID], "fields": f}


func _state(gems: Dictionary = {}, collection: Variant = null) -> Dictionary:
	var st := {"profile": {"has": true, "name": "Ava", "icon": ""}, "decks": {"has": true, "list": []}}
	if not gems.is_empty():
		st["gems"] = gems
	if collection != null:
		st["collection"] = {"has": true, "data": CardCollection.clean(collection)}
	return st


func test_the_collection_round_trips_through_the_document() -> void:
	var c := CardCollection.grant(FUSION, "holo", "alt", "ultra")
	CardCollection.grant(UNIT)   # owner, 11 Dec 2026: only a card the player owns gains mastery
	CardCollection.record_plays({UNIT: 4})
	var cp := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	_run(cp, 2)
	var f := _fields(_commits()[0])
	assert_str(String(f["collection_enc"]["stringValue"])).is_equal("json")
	var back := CloudProfile.decode_doc({"fields": f})
	assert_bool(back["collection"]["has"]).is_true()
	assert_str(back["collection"]["data"]["copies"][0]["uid"]).is_equal(c["uid"])
	assert_int(int(back["collection"]["data"]["mastery"][str(UNIT)]["plays"])).is_equal(4)


func test_no_collection_writes_no_collection_fields() -> void:
	var cp := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(200, {})
	PlayerProfile.save("Mira", PlayerProfile.default_icon())
	_run(cp, 2)
	var f := _fields(_commits()[0])
	assert_bool(f.has("collection")).is_false()
	assert_bool(f.has("collection_enc")).is_false()


func test_pull_merges_the_cloud_collection_and_pushes_the_union() -> void:
	var mine := CardCollection.grant(UNIT, "foil")
	CardCollection.record_plays({UNIT: 2})
	var remote := {"copies": [{"uid": "cloudcopy1", "id": FUSION, "finish": "gilded", "src": "spin"}],
		"mastery": {str(UNIT): {"plays": 9, "wins": 1}}}
	var cp := _cp()
	var got: Array = []
	cp.restored_cb = func(parts: Array) -> void: got.append_array(parts)
	net.reply_signup(UID)
	net.reply(200, _doc(_state({}, remote)))
	net.reply(200, {})
	_run(cp, 3)
	assert_array(got).contains(["collection"])
	CardCollection.reset_cache()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	assert_int(CardCollection.owned_count(FUSION)).is_equal(1)
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(9)
	var pushed := CloudProfile.decode_doc({"fields": _fields(_commits()[0])})
	var uids: Array = pushed["collection"]["data"]["copies"].map(func(x): return x["uid"])
	assert_array(uids).contains_exactly_in_any_order([mine["uid"], "cloudcopy1"])


func test_spent_gems_never_come_back_from_an_older_backup() -> void:
	# The backup holds 1000 gems; offline, this install spent 800 of them (the push never happened).
	GemBank.add(1000)
	assert_bool(GemBank.spend(800)).is_true()
	var cp := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_state({"has": true, "n": 1000, "spent": 0})))
	net.reply(200, {})
	_run(cp, 3)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(200)
	assert_int(GemBank.spent()).is_equal(800)
	assert_str(String(_fields(_commits()[0])["gems_spent"]["integerValue"])).is_equal("800")


func test_gems_earned_elsewhere_still_arrive() -> void:
	GemBank.add(300)
	assert_bool(GemBank.spend(100)).is_true()    # earned 300, spent 100, 200 left
	var cp := _cp()
	net.reply_signup(UID)
	net.reply(200, _doc(_state({"has": true, "n": 500, "spent": 0})))   # the cloud saw 500 earned
	net.reply(200, {})
	_run(cp, 3)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(400)    # 500 earned - 100 spent
	assert_int(GemBank.spent()).is_equal(100)


func test_merge_gems_rule() -> void:
	assert_dict(CloudProfile.merge_gems({"has": false}, {"n": 70, "spent": 30})).is_equal({"n": 70, "spent": 30})
	assert_dict(CloudProfile.merge_gems({"has": true, "n": 900, "spent": 0}, {"n": 480, "spent": 0})).is_equal({"n": 900, "spent": 0})
	assert_dict(CloudProfile.merge_gems({"has": true, "n": 100, "spent": 0}, {"n": 480, "spent": 0})).is_equal({"n": 480, "spent": 0})
	assert_dict(CloudProfile.merge_gems({"has": true, "n": 0, "spent": 900}, {"n": 100, "spent": 0})).is_equal({"n": 0, "spent": 900})


func test_a_refused_push_with_the_new_fields_falls_back_to_the_older_shape() -> void:
	CardCollection.grant(UNIT)
	GemBank.add(50)
	var cp := _cp()
	net.reply_signup(UID)
	net.reply(404)
	net.reply(403, {"error": {"code": 403, "status": "PERMISSION_DENIED"}})
	net.reply(200, {})
	_run(cp, 4)
	var commits := _commits()
	assert_int(commits.size()).is_equal(2)
	assert_bool(_fields(commits[0]).has("collection")).is_true()
	var second := _fields(commits[1])
	assert_bool(second.has("collection")).is_false()
	assert_bool(second.has("gems_spent")).is_false()
	assert_str(String(second["gems"]["integerValue"])).is_equal("50")
	assert_bool(cp.legacy_fields).is_true()
	assert_bool(cp.enabled).is_true()


func test_hostile_cloud_collections_are_cleaned() -> void:
	var f := _cp().build_fields(_state(), UID)
	f["collection_enc"] = {"stringValue": "json"}
	f["collection"] = {"stringValue": "{\"copies\": [{\"uid\": 5}, {\"uid\": \"ok\", \"id\": 7, \"finish\": \"<b>\"}], \"mastery\": 3}"}
	var st := CloudProfile.decode_doc({"fields": f})
	assert_int(st["collection"]["data"]["copies"].size()).is_equal(1)
	assert_str(st["collection"]["data"]["copies"][0]["finish"]).is_equal("common")
	f["collection"] = {"stringValue": "not json"}
	assert_bool(CloudProfile.decode_doc({"fields": f})["collection"]["has"]).is_false()


func test_deck_variants_ride_with_the_cloud_decks() -> void:
	var list := CloudProfile.canonical_decks([{"name": "V", "cards": [UNIT, UNIT], "variants": {str(UNIT): ["holo"]}},
		{"name": "Plain", "cards": [UNIT]}])
	assert_dict(list[0]["variants"]).is_equal({str(UNIT): ["holo"]})
	assert_bool(list[1].has("variants")).is_false()


func test_a_large_collection_is_gzipped_within_the_cap() -> void:
	var copies := []
	for i in 4000:
		copies.append({"uid": "%016x" % i, "id": UNIT, "finish": "foil", "t": 1765400000, "src": "spin"})
	var enc := CloudProfile.encode_collection({"copies": copies})
	assert_str(enc["enc"]).is_equal("gzip64")
	assert_int(String(enc["body"]).length()).is_less_equal(CloudProfile.MAX_COLLECTION_BODY)
