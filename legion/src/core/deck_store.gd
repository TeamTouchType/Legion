class_name DeckStore
extends RefCounted
## Locally saved custom decks. Stored in user://decks.json as [{name, cards: [card ids], description, created}].
## `description` (owner feedback 6 Dec 2026, D12) is the player's free text about the deck, multi-line, at
## most MAX_DESCRIPTION characters; decks saved before it existed load with "".
## `created` (owner feedback 7 Dec 2026, B8: the "Recently created" sort) is when the deck was first saved, in
## Unix milliseconds, never reused (each new deck gets a later time than every deck saved before it). Saving
## again under the same name, renaming and editing keep it; a copy is a new deck. Decks saved before it existed
## get one the first time the list is read, written back once: the deck file's modified time, less one
## millisecond per place from the end of the list. The file lists decks in the order they were last saved
## (a save moves a deck to the end), so they keep that order, newest last, and all rank older than any deck
## created afterwards.
## The Decks page's sort (B8) is remembered here too: sort_mode() / set_sort_mode(), in the [decks] section
## of the settings file (ui_settings.cfg; automated runs use the test file).
## Main/Extra placement is decided by each card's category when a game starts, so a deck is
## one id list.
##
## Size caps (owner answers 2026-10-17 section 1, F16): the combined Main + Extra Deck holds at
## most MAX_CARDS cards, and at most MAX_EXTRA of those may be Extra Deck cards. Category mix and
## duplicates stay unrestricted. The caps are enforced the same way everywhere a custom deck is
## built or used: editing (`add_block_reason`), saving (`validate`) and the start-of-series
## check (Series `custom_deck` calls `validate`). Loading never trims a deck: an oversized save
## from before the cap is listed and opened intact, can only shrink, and saves again once legal.
##
## Card collection (owner, 10 Dec 2026, design/card-collection.md): a deck also stores which owned variant each copy
## of a card uses, `"variants": {"<id>": [variant key, ...]}` (CardCollection.variant_key; one key per copy, in deck
## order; a deck saved before it, or a copy without a key, uses Common). A custom deck may hold a card at most
## CardCollection.deck_limit times (the copies owned; Basic Units too since 11 Dec 2026): deck_problems lists what breaks that and
## play_block_reason refuses to start such a deck. Loading never drops cards over it; the deck shows as incomplete.

## The player's saved decks. Automated runs (GdUnit, `-s` dev scripts and `--*-shots` drivers) use
## TEST_PATH instead, so a test can never overwrite or delete the player's real decks. Parallel
## test runs used to back up and restore the real file and could lose it.
static var PATH := _default_path()
## Bumped by every write of the decks file; CloudProfile (src/net) watches it to back the decks up
## (docs/cloud-profiles.md).
static var revision: int = 0
const PLAYER_PATH := "user://decks.json"
const TEST_PATH := "user://test_decks.json"


static func _default_path() -> String:
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "-s" or args[i] == "--script" or String(args[i]).contains("GdUnitCmdTool"):
			return TEST_PATH
	for a in OS.get_cmdline_user_args():
		if String(a).contains("shots"):
			return TEST_PATH
	return PLAYER_PATH
## Most cards in a deck, Main and Extra Deck combined.
const MAX_CARDS := 99
## Most Extra Deck (Fusion / Arcane / Spirit) cards, counted within MAX_CARDS.
const MAX_EXTRA := 15
## Most characters in a deck's description.
const MAX_DESCRIPTION := 280


static func list() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (d is Array):
		return []
	var out := []
	var legacy := false
	for e in d:
		if not (e is Dictionary):
			continue
		var c := int(e.get("created", 0)) if (e.get("created") is float or e.get("created") is int) else 0
		legacy = legacy or c <= 0
		# L23: a deck saved with a transformation-only form (Symbiote Larva / Siphonophore) lists its base card.
		var cards := CardDB.sanitize_deck(e.get("cards", []) if e.get("cards") is Array else [])
		out.append({"name": String(e.get("name", "Deck")), "cards": cards,
			"description": clean_description(e.get("description", "")), "created": c,
			"variants": clean_variants(e.get("variants", {}), cards)})
	if legacy:
		_date_legacy(out)
	return out


## B8: gives every deck without a created time one (see the header) and writes the file back once.
static func _date_legacy(decks: Array) -> void:
	var base := int(FileAccess.get_modified_time(PATH)) * 1000
	if base <= 0:
		base = now_ms()
	var n := decks.size()
	for i in n:
		if int(decks[i]["created"]) <= 0:
			decks[i]["created"] = base - (n - i)
	_write(decks)


## The time now in Unix milliseconds.
static func now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## A created time for a deck saved now: now, or one millisecond after the newest deck in `decks` when that is
## later (several decks saved in the same millisecond still rank in the order they were made).
static func _next_created(decks: Array) -> int:
	var t := now_ms()
	for e in decks:
		t = maxi(t, int(e.get("created", 0)) + 1)
	return t


## Saves (or replaces by name) a deck. `description` null keeps the description the deck already has
## under that name ("" for a new deck); a String replaces it (trimmed to MAX_DESCRIPTION). `created` 0 keeps
## the created time the deck already has under that name (a new name: now); above 0 sets it (a rename
## carries the old deck's time over).
## `variants` null keeps the variant choices the deck already has under that name (trimmed to `cards`); a Dictionary
## replaces them (see the header).
static func save_deck(name: String, cards: Array, description: Variant = null, created: int = 0,
		variants: Variant = null) -> void:
	var all := list()
	var desc := ""
	var when := 0
	var vars: Variant = {}
	for e in all:
		if e["name"] == name:
			desc = String(e["description"])
			when = int(e["created"])
			vars = e.get("variants", {})
	if variants != null:
		vars = variants
	if description != null:
		desc = clean_description(description)
	if created > 0:
		when = created
	if when <= 0:
		when = _next_created(all)
	var decks := all.filter(func(e): return e["name"] != name)
	var ids := cards.map(func(i): return int(i))
	var d := {"name": name, "cards": ids, "description": desc, "created": when}
	var vclean := clean_variants(vars, ids)
	if not vclean.is_empty():
		d["variants"] = vclean
	decks.append(d)
	_write(decks)


## Renames saved deck `from` to `to` keeping its created time; `cards` / `description` (null: the deck's
## own) are saved with it. False when `from` does not exist or `to` is empty or taken by another deck.
static func rename_deck(from: String, to: String, cards: Variant = null, description: Variant = null,
		variants: Variant = null) -> bool:
	var all := list()
	var e: Dictionary = {}
	for x in all:
		if x["name"] == from:
			e = x
	if e.is_empty() or to == "" or (to != from and all.any(func(x): return x["name"] == to)):
		return false
	delete_deck(from)
	save_deck(to, e["cards"] if cards == null else cards, e["description"] if description == null else description,
		int(e["created"]), e.get("variants", {}) if variants == null else variants)
	return true


## When saved deck `name` was first saved (Unix ms; 0 when there is no such deck).
static func created_of(name: String) -> int:
	for e in list():
		if e["name"] == name:
			return int(e["created"])
	return 0


## The description of saved deck `name` ("" when it has none or does not exist).
static func description_of(name: String) -> String:
	for e in list():
		if e["name"] == name:
			return String(e["description"])
	return ""


## Sets the description of saved deck `name` and keeps its cards; false when there is no such deck.
static func set_description(name: String, text: String) -> bool:
	for e in list():
		if e["name"] == name:
			save_deck(name, e["cards"], text)
			return true
	return false


## A description as stored: a String, at most MAX_DESCRIPTION characters (anything else is "").
static func clean_description(v: Variant) -> String:
	if not (v is String or v is StringName):
		return ""
	return String(v).left(MAX_DESCRIPTION)


static func delete_deck(name: String) -> void:
	_write(list().filter(func(e): return e["name"] != name))


## B8 (owner, 7 Dec 2026): the Decks page's sort, remembered across screens and restarts. Keys of SORTS.
const SORT_PLAYED := "played"
const SORT_CREATED := "created"
const SORT_NAME := "name"
const SORT_CARDS := "cards"
## The sorts in menu order: [key, label].
const SORTS := [[SORT_PLAYED, "Last played"], [SORT_CREATED, "Recently created"], [SORT_NAME, "Name"], [SORT_CARDS, "Cards"]]
## The settings file the sort is kept in (the player's ui_settings.cfg; automated runs a test file, as decks).
static var PREFS_PATH := "user://test_ui_settings.cfg" if _default_path() == TEST_PATH else "user://ui_settings.cfg"
const PREFS_SECTION := "decks"
const PREFS_SORT_KEY := "sort"


## The remembered sort (a SORTS key; "played" until one is chosen or when the saved one is unknown).
static func sort_mode() -> String:
	var cf := ConfigFile.new()
	if cf.load(PREFS_PATH) != OK:
		return SORT_PLAYED
	var m := String(cf.get_value(PREFS_SECTION, PREFS_SORT_KEY, SORT_PLAYED))
	return m if sort_keys().has(m) else SORT_PLAYED


## Remembers sort `m` (a SORTS key; anything else is ignored), keeping the file's other sections.
static func set_sort_mode(m: String) -> void:
	if not sort_keys().has(m):
		return
	var cf := ConfigFile.new()
	cf.load(PREFS_PATH)   # a missing file is fine
	cf.set_value(PREFS_SECTION, PREFS_SORT_KEY, m)
	cf.save(PREFS_PATH)


## The sort keys in menu order.
static func sort_keys() -> Array:
	return SORTS.map(func(e): return String(e[0]))


static func _write(decks: Array) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(decks, " "))
	revision += 1


## Counts for display: {main, extra} given a deck's card ids.
static func split_counts(cards: Array) -> Dictionary:
	var main := 0
	var extra := 0
	for id in cards:
		if CardDB.has(int(id)) and CardDB.is_extra_category(CardDB.get_def(int(id))["category"]):
			extra += 1
		else:
			main += 1
	return {"main": main, "extra": extra}


## True when card `id` belongs in the Extra Deck (unknown ids count as Main).
static func is_extra(id: int) -> bool:
	return CardDB.has(id) and CardDB.is_extra_category(CardDB.get_def(id)["category"])


## Why one more copy of card `id` cannot join a deck holding `main` + `extra` cards, or ""
## when it can. The editor uses this to disable its Add action (legal-action availability).
static func add_block_reason(main: int, extra: int, id: int) -> String:
	if CardDB.is_disabled(id):
		return DISABLED_REASON
	if main + extra >= MAX_CARDS:
		return "The deck is full."
	if is_extra(id) and extra >= MAX_EXTRA:
		return "The Extra Deck is full."
	return ""


## Why a disabled card (CardDB.DISABLED) cannot be added.
const DISABLED_REASON := "This card is disabled for now. A deck that holds it plays without it."


## Why deck `cards` (id list) is not legal to save or play, or "" when it is.
static func validate(cards: Array) -> String:
	var c := split_counts(cards)
	var total: int = c["main"] + c["extra"]
	if total > MAX_CARDS:
		return "This deck has %d cards; a deck holds at most %d. Remove cards first." % [total, MAX_CARDS]
	if c["extra"] > MAX_EXTRA:
		return "This deck has %d Extra Deck cards; at most %d are allowed. Remove some first." % [c["extra"], MAX_EXTRA]
	return ""


# ---------------------------------------------------------------------------------- card collection (10 Dec 2026)

## Removes card `id`'s variant choices from every saved deck; the decks keep the card (CardCollection.dev_reset: its
## copies are gone, so its deck copies read as Common). Writes the file once; returns how many decks changed.
static func drop_variants(id: int) -> int:
	var all := list()
	var n := 0
	for e in all:
		var v: Variant = e.get("variants", {})
		if v is Dictionary and (v as Dictionary).has(str(id)):
			(v as Dictionary).erase(str(id))
			n += 1
		if e.get("variants") is Dictionary and (e["variants"] as Dictionary).is_empty():
			e.erase("variants")   # as save_deck writes a deck without choices
	if n > 0:
		_write(all)
	return n


## A deck's variant choices as stored: {"<id>": [variant key, ...]} for ids in `cards` only, each list at most as long
## as the card's count in `cards`, unknown keys read as "common"; empty lists and lists of only "common" dropped.
static func clean_variants(v: Variant, cards: Array) -> Dictionary:
	var out := {}
	if not (v is Dictionary):
		return out
	var counts := {}
	for i in cards:
		counts[int(i)] = int(counts.get(int(i), 0)) + 1
	for k in v:
		var ks := str(k)
		if not ks.is_valid_int() or not counts.has(int(ks)) or not (v[k] is Array):
			continue
		var keys: Array = []
		for x in (v[k] as Array):
			if keys.size() >= int(counts[int(ks)]):
				break
			keys.append(String(x) if (x is String and CardCollection.is_variant_key(String(x))) else "common")
		if keys.any(func(x): return x != "common"):
			out[str(int(ks))] = keys
	return out


## The variant keys deck `deck` ({cards, variants}) shows for card `id`, one per copy in deck order, resolved against
## the copies owned (CardCollection.resolve_variants).
static func variants_for(deck: Dictionary, id: int) -> Array:
	var n := 0
	for i in deck.get("cards", []):
		if int(i) == id:
			n += 1
	var want: Variant = (deck.get("variants", {}) as Dictionary).get(str(id), []) if deck.get("variants") is Dictionary else []
	return CardCollection.resolve_variants(id, n, want if want is Array else [])


## What stops custom deck `deck` (a deck dictionary with "cards", or a card id list) being played for want of copies:
## [{"id", "name", "kind": "unowned" (none owned) | "too_many" (fewer owned than the deck holds), "have", "need"}] in
## catalogue order; [] when every card is owned often enough. Free cards (CardCollection.is_free; none today), disabled cards (played
## without) and unknown ids are skipped.
static func deck_problems(deck: Variant) -> Array:
	var cards: Array = deck if deck is Array else ((deck as Dictionary).get("cards", []) if deck is Dictionary else [])
	var counts := {}
	for i in CardDB.sanitize_deck(cards):
		var id := int(i)
		if CardDB.has(id) and not CardDB.is_disabled(id) and not CardCollection.is_free(id):
			counts[id] = int(counts.get(id, 0)) + 1
	var out := []
	for id in CardDB.sort_ids(counts.keys()):
		var have := CardCollection.owned_count(int(id))
		var need := int(counts[id])
		if have < need:
			out.append({"id": int(id), "name": String(CardDB.get_def(int(id))["name"]),
				"kind": "unowned" if have == 0 else "too_many", "have": have, "need": need})
	return out


## The copies deck `deck` lacks in total (sum of need - have over deck_problems).
static func missing_copies(deck: Variant) -> int:
	var n := 0
	for p in deck_problems(deck):
		n += int(p["need"]) - int(p["have"])
	return n


## Why custom deck `deck` ({cards, ...} or an id list) cannot start a game, or "" when it can: the size caps (validate)
## or cards not owned often enough (deck_problems). Structure, draft, campaign and bot decks never ask this.
static func play_block_reason(deck: Variant) -> String:
	var cards: Array = deck if deck is Array else ((deck as Dictionary).get("cards", []) if deck is Dictionary else [])
	var err := validate(cards)
	if err != "":
		return err
	var n := missing_copies(cards)
	if n > 0:
		return "Incomplete: %d card%s not owned." % [n, "" if n == 1 else "s"]
	return ""
