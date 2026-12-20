class_name GemBank
extends RefCounted
## The player's gem total. Gems are earned by series against the bot whose deck the bot picked (SeriesGems), by campaign
## runs (CampaignRun), once by finishing the tutorial (TutorialReward) and by the gem shop's packs (GemShop: an instant
## award, no payment yet). Amounts: mode_config.json "gems" (see amount()).
##
## Saved in the [progress] section of the same settings file as the profile (PlayerProfile.settings_path(), its
## TEST path in automated runs), and backed up with the cloud profile (CloudProfile watches `revision`).

const SECTION := "progress"
const KEY := "gems"
const SPENT_KEY := "spent"

## Bumped by every change; CloudProfile watches it. events().changed fires after every change, for what shows the total.
static var revision: int = 0
static var _total: int = -1
static var _loaded_path: String = ""


## The change notifier: `GemBank.events().changed.connect(...)`.
class Events extends RefCounted:
	signal changed


static var _events: Events = null


static func events() -> Events:
	if _events == null:
		_events = Events.new()
	return _events


## Forgets the loaded total (the next read reloads the file). Test hook.
static func reset_cache() -> void:
	_total = -1
	_loaded_path = ""


static func _load() -> void:
	var p := PlayerProfile.settings_path()
	if _loaded_path == p and _total >= 0:
		return
	_loaded_path = p
	_total = maxi(0, int(UserSettings.value(SECTION, KEY, 0, p)))


## The only place gems are written: the total, with `more` ({key: value} of [progress]) in the same write. Keeps the
## total in memory and the revision in step. False when the file could not be written: the total then counts for this
## run and goes to disk with the next change.
static func _commit(total_n: int, more: Dictionary = {}) -> bool:
	_load()
	_total = maxi(0, total_n)
	var values := {KEY: _total}
	values.merge(more)
	revision += 1
	var written := UserSettings.store(SECTION, values, _loaded_path) == OK
	events().changed.emit()
	return written


## The player's gems.
static func total() -> int:
	_load()
	return _total


## Adds `n` gems (n <= 0 changes nothing) and saves. Returns the new total.
static func add(n: int) -> int:
	if n > 0:
		_commit(total() + n)
	return total()


## Spends `n` gems (card collection, 10 Dec 2026: buying and spinning card copies) and saves, adding `n` to spent()
## in the same write. False (nothing spent) when `n` <= 0 or fewer than `n` gems are banked.
static func spend(n: int) -> bool:
	if n <= 0 or total() < n:
		return false
	set_total_spent(total() - n, spent() + n)
	return true


## Gems spent on this install over all time ([progress] spent; 0 before anything was spent). With total() it gives
## the gems ever earned, so the cloud backup can merge two copies without bringing spent gems back (CloudProfile).
static func spent() -> int:
	var v: Variant = UserSettings.value(SECTION, SPENT_KEY, 0, PlayerProfile.settings_path())
	return maxi(0, int(v)) if (v is int or v is float) else 0


## Sets the total and the spent counter in one write (a purchase; a cloud restore).
static func set_total_spent(total_n: int, spent_n: int) -> void:
	_commit(total_n, {SPENT_KEY: maxi(0, spent_n)})


## Sets the total (clamped at 0) and saves; used when the cloud copy restores a larger total.
static func set_total(n: int) -> void:
	_commit(n)


## True when a saved total exists ([progress] gems was ever written on this install). CloudProfile restores the
## cloud copy's total when it is missing (a new install).
static func has_saved() -> bool:
	return UserSettings.has(SECTION, KEY, PlayerProfile.settings_path())


## Payouts already made, by key (newest last, at most PAID_KEEP): a multiplayer series' gems are paid once per seat
## even if its end is shown again (a reconnect, a new game screen). Saved with the total, in the same write.
const PAID_KEY := "paid"
## A series has one key per game.
const PAID_KEEP := 256


## The keys of the payouts already made on this install.
static func paid_keys() -> Array:
	return UserSettings.value(SECTION, PAID_KEY, [], PlayerProfile.settings_path())


## True when payout `key` was already made on this install.
static func was_paid(key: String) -> bool:
	return key != "" and paid_keys().has(key)


## Adds `n` gems as payout `key`, once: a key already paid adds nothing and returns false. The total and the key
## are saved in one write. An empty key is a plain add().
static func add_once(key: String, n: int) -> bool:
	if key == "":
		add(n)
		return n > 0
	if was_paid(key):
		return false
	add_once_many({key: n})
	return true


## Adds every payout of `entries` ({key: gems}) not yet made, in one write (owner, 10 Dec 2026: gems are banked when
## earned or on any way out, never twice). Keys already paid and empty keys are skipped; a key worth 0 gems still counts
## as paid. Returns the gems added.
static func add_once_many(entries: Dictionary) -> int:
	var paid := paid_keys().duplicate()
	var before := paid.size()
	var added := 0
	for k in entries:
		var key := str(k)
		if key == "" or paid.has(key):
			continue
		paid.append(key)
		added += maxi(0, int(entries[k]))
	if paid.size() > before:
		_commit(total() + added, {PAID_KEY: paid.slice(-PAID_KEEP)})
	return added


## What each campaign run was paid so far ({run key: gems}, the run paid last at the end, at most RUNS_KEEP: only one run is
## saved at a time). In the same file as the total, so a payment and its record are one write.
const RUNS_KEY := "paid_runs"
const RUNS_KEEP := 16


## The gems campaign run `key` was paid so far on this install.
static func paid_to_run(key: String) -> int:
	return int(_paid_runs().get(key, 0))


static func _paid_runs() -> Dictionary:
	var v: Variant = UserSettings.value(SECTION, RUNS_KEY, {}, PlayerProfile.settings_path())
	return v if v is Dictionary else {}


## Pays campaign run `key` up to `due` gems in all: what is missing of it, in one write with the record. `known` is what the
## run itself says it was paid (a run banked by a release that kept no record here). Returns the gems added; 0, and nothing
## changed, when nothing is missing or the write failed.
static func pay_run(key: String, due: int, known: int = 0) -> int:
	var runs := _paid_runs().duplicate()
	var n := due - maxi(known, int(runs.get(key, 0)))
	if n <= 0:
		return 0
	runs.erase(key)
	runs[key] = due
	while runs.size() > RUNS_KEEP:
		runs.erase(runs.keys()[0])
	return n if _add_recorded(n, {RUNS_KEY: runs}) else 0


## Adds `n` gems and sets the flag `flag` of [progress] in one write: a reward given once. False, and nothing changed,
## when the write failed.
static func add_with_flag(n: int, flag: String) -> bool:
	return _add_recorded(n, {flag: true})


## Adds `n` gems with `record` ({key: value} of [progress]) in one write. When it fails the total is as before: gems counted
## without their record would be paid again.
static func _add_recorded(n: int, record: Dictionary) -> bool:
	var before := total()
	if _commit(before + maxi(0, n), record):
		return true
	_total = before
	events().changed.emit()
	return false


## True when the flag `flag` was set (add_with_flag).
static func has_flag(flag: String) -> bool:
	return bool(UserSettings.value(SECTION, flag, false, PlayerProfile.settings_path()))


## The gem amount for `what` from mode_config.json's "gems" block ({"mp_win", "mp_loss", "combat", "elite",
## "boss", "rest", "unknown"}); `fallback` when it is missing.
static func amount(what: String, fallback: int = 0) -> int:
	var cfg = Series.load_mode_config()
	if not (cfg is Dictionary):
		return fallback
	return int(((cfg as Dictionary).get("gems", {}) as Dictionary).get(what, fallback))


## Text for a gem count in the top bars ("2,480").
static func text(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
