class_name GemBank
extends RefCounted
## The player's gem total (owner, 9 Dec 2026, feedback batch 4: "We're not gonna do anything with these gems
## yet, just start counting them where the current placeholder gem count is"). Gems are earned by series against the
## bot whose deck the bot picked (per game, paid at the end of the series; SeriesGems), by campaign runs (per room,
## paid when the run ends) and, for now, by the gem shop's packs (GemShop: an instant award, no payment yet); games
## against a friend (LAN, Steam) and the tutorial pay none (owner, 10 Dec 2026, batch b). Amounts:
## mode_config.json "gems" (see amount()).
##
## Saved in the [progress] section of the same settings file as the profile (PlayerProfile.settings_path(), its
## TEST path in automated runs), and backed up with the cloud profile (CloudProfile watches `revision`).

const SECTION := "progress"
const KEY := "gems"
const SPENT_KEY := "spent"

## Bumped by every change; CloudProfile and the top bars watch it.
static var revision: int = 0
static var _total: int = -1
static var _loaded_path: String = ""


## Forgets the loaded total (the next read reloads the file). Test hook.
static func reset_cache() -> void:
	_total = -1
	_loaded_path = ""


static func _load() -> void:
	var p := PlayerProfile.settings_path()
	if _loaded_path == p and _total >= 0:
		return
	_loaded_path = p
	var cf := ConfigFile.new()
	_total = maxi(0, int(cf.get_value(SECTION, KEY, 0))) if cf.load(p) == OK else 0


## The player's gems.
static func total() -> int:
	_load()
	return _total


## Adds `n` gems (n <= 0 changes nothing) and saves. Returns the new total.
static func add(n: int) -> int:
	_load()
	if n <= 0:
		return _total
	set_total(_total + n)
	return _total


## Spends `n` gems (card collection, 10 Dec 2026: buying and spinning card copies) and saves, adding `n` to spent()
## in the same write. False (nothing spent) when `n` <= 0 or fewer than `n` gems are banked.
static func spend(n: int) -> bool:
	_load()
	if n <= 0 or _total < n:
		return false
	set_total_spent(_total - n, spent() + n)
	return true


## Gems spent on this install over all time ([progress] spent; 0 before anything was spent). With total() it gives
## the gems ever earned, so the cloud backup can merge two copies without bringing spent gems back (CloudProfile).
static func spent() -> int:
	var cf := ConfigFile.new()
	if cf.load(PlayerProfile.settings_path()) != OK:
		return 0
	var v = cf.get_value(SECTION, SPENT_KEY, 0)
	return maxi(0, int(v)) if (v is int or v is float) else 0


## Sets the total and the spent counter in one write (a purchase; a cloud restore).
static func set_total_spent(total_n: int, spent_n: int) -> void:
	_load()
	_total = maxi(0, total_n)
	var cf := ConfigFile.new()
	cf.load(PlayerProfile.settings_path())
	cf.set_value(SECTION, KEY, _total)
	cf.set_value(SECTION, SPENT_KEY, maxi(0, spent_n))
	cf.save(PlayerProfile.settings_path())
	revision += 1


## Sets the total (clamped at 0) and saves; used by add() and when the cloud copy restores a larger total.
static func set_total(n: int) -> void:
	_load()
	_total = maxi(0, n)
	var cf := ConfigFile.new()
	cf.load(PlayerProfile.settings_path())   # keep the other sections ([profile], [customise], [ui] ...)
	cf.set_value(SECTION, KEY, _total)
	cf.save(PlayerProfile.settings_path())
	revision += 1


## True when a saved total exists ([progress] gems was ever written on this install). CloudProfile restores the
## cloud copy's total when it is missing (a new install).
static func has_saved() -> bool:
	var cf := ConfigFile.new()
	return cf.load(PlayerProfile.settings_path()) == OK and cf.has_section_key(SECTION, KEY)


## Payouts already made, by key (newest last, at most PAID_KEEP): a multiplayer series' gems are paid once per seat
## even if its end is shown again (a reconnect, a new game screen). Saved with the total, in the same write.
const PAID_KEY := "paid"
## Owner, 10 Dec 2026: a multiplayer series is paid game by game (one key per game), so more keys are kept.
const PAID_KEEP := 256


## True when payout `key` was already made on this install.
static func was_paid(key: String) -> bool:
	if key == "":
		return false
	var cf := ConfigFile.new()
	if cf.load(PlayerProfile.settings_path()) != OK:
		return false
	return (cf.get_value(SECTION, PAID_KEY, []) as Array).has(key)


## Adds `n` gems as payout `key`, once: a key already paid adds nothing and returns false. The total and the key
## are saved in one write. An empty key is a plain add().
static func add_once(key: String, n: int) -> bool:
	if key == "":
		add(n)
		return n > 0
	if was_paid(key):
		return false
	_load()
	_total = maxi(0, _total + maxi(0, n))
	var cf := ConfigFile.new()
	cf.load(PlayerProfile.settings_path())
	var paid: Array = (cf.get_value(SECTION, PAID_KEY, []) as Array).duplicate()
	paid.append(key)
	while paid.size() > PAID_KEEP:
		paid.pop_front()
	cf.set_value(SECTION, KEY, _total)
	cf.set_value(SECTION, PAID_KEY, paid)
	cf.save(PlayerProfile.settings_path())
	revision += 1
	return true


## Adds every payout of `entries` ({key: gems}) not yet made, in one write (owner, 10 Dec 2026: gems are banked when
## earned or on any way out, never twice). Keys already paid and empty keys are skipped. Returns the gems added.
static func add_once_many(entries: Dictionary) -> int:
	var cf := ConfigFile.new()
	cf.load(PlayerProfile.settings_path())
	var paid: Array = (cf.get_value(SECTION, PAID_KEY, []) as Array).duplicate()
	var added := 0
	var fresh := false
	for k in entries:
		var key := str(k)
		if key == "" or paid.has(key):
			continue
		paid.append(key)
		added += maxi(0, int(entries[k]))
		fresh = true
	if not fresh:
		return 0
	_load()
	_total = maxi(0, _total + added)
	while paid.size() > PAID_KEEP:
		paid.pop_front()
	cf.set_value(SECTION, KEY, _total)
	cf.set_value(SECTION, PAID_KEY, paid)
	cf.save(PlayerProfile.settings_path())
	revision += 1
	return added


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
