class_name SeriesDraft
extends RefCounted
## The draft of a series: each drafting seat picks cards category by category, one from each offer, in any order of
## categories, and chooses its basic unit. Owns both seats' draft state and the rules of the draft commands; the Series
## it belongs to is passed in, gives the settings (cfg "draft"), the random numbers and the observers, and takes the deck
## (deck()) when a draft is confirmed. Drafts are not saved: a series is only saved between games.
##
## Commands of seat p:
##   {"t": "draft_category", "category": c}  open category c (any with picks left)
##   {"t": "draft_pick", "index": i}         take card i of the open category's offer
##   {"t": "draft_basic", "basic_type": T, "basic_race": R}  choose the basic unit (any time before confirming)
##   {"t": "draft_bonus", "card_id": id}     every card drafted: add one bonus card (bonus_options), -1 takes it back
##   {"t": "draft_confirm"}                  every card drafted and a basic unit chosen: the deck is final

## The categories in display order. The basic unit is not one: it is chosen, not drafted.
const CATEGORIES := ["unit", "spell", "trap", "power", "extra"]
## Player-facing names of the categories.
const LABELS := {"unit": "Unit", "spell": "Spell", "trap": "Trap", "power": "Power", "extra": "Extra Deck"}
## Upper bound per category (a sanity limit, not a deck rule).
const MAX_PER_CATEGORY := 40
## A count older configurations carry for the basic unit: accepted and ignored.
const LEGACY_BASIC_KEY := "basic"
## The bonus cards when mode_config.json has no `draft_bonus_cards`.
const BONUS_DEFAULT := [82, 83]

## Per seat, {} when it does not draft:
##   left           picks left by category
##   current        the open category ("": none)
##   offers         the offer drawn for each category, kept until a card is taken from it, so switching never re-rolls
##   offer          the open category's offer
##   picked         the cards taken; drafted_order: the categories in the order they were first picked from
##   step, total    cards taken, cards to take
##   basic, bonus   the chosen basic unit and bonus card (-1: none)
var seats: Array = [{}, {}]


# ---------------------------------------------------------------- the composition

## Why composition `q` ({category: picks}) is unusable, "" when it is fine: whole numbers from 0 to MAX_PER_CATEGORY, no
## unknown category, at least one pick.
static func validate_quota(q: Variant) -> String:
	if not (q is Dictionary):
		return "The draft composition is missing."
	for k in q:
		if String(k) == LEGACY_BASIC_KEY:
			continue
		if not (String(k) in CATEGORIES):
			return "Unknown draft category \"%s\"." % String(k)
	var total := 0
	for cat in CATEGORIES:
		var v: Variant = q.get(cat, 0)
		if not (v is int or v is float) or float(v) != floorf(float(v)):
			return "%s picks must be a whole number." % LABELS[cat]
		if int(v) < 0 or int(v) > MAX_PER_CATEGORY:
			return "%s picks must be between 0 and %d." % [LABELS[cat], MAX_PER_CATEGORY]
		total += int(v)
	if total <= 0:
		return "Choose at least one card to draft."
	return ""


## The categories of `q` with at least one pick, in display order.
static func categories_of(q: Dictionary) -> Array:
	return CATEGORIES.filter(func(cat): return int(q.get(cat, 0)) > 0)


## `q` in words: "9 Unit, 3 Spell, ..." (categories without picks left out).
static func composition_text(q: Dictionary) -> String:
	return ", ".join(categories_of(q).map(func(cat): return "%d %s" % [int(q[cat]), LABELS[cat]]))


## The bonus cards a series with settings `cfg` lets a seat add ("draft_bonus_cards", the offerable ones).
static func bonus_options(cfg: Dictionary) -> Array:
	var raw: Variant = cfg.get("draft_bonus_cards", BONUS_DEFAULT)
	var out := []
	if raw is Array:
		for x in raw:
			if (x is int or x is float) and CardOffers.is_offerable(int(x)) and not (int(x) in out):
				out.append(int(x))
	return out


# ---------------------------------------------------------------- a seat's draft

## Starts seat `p`'s draft (settings: cfg "draft"): the first category open with its offer drawn, no basic unit chosen.
func start(s: Series, p: int) -> void:
	var quota: Dictionary = s.cfg["draft"]["quota"]
	var cats := categories_of(quota)
	var left := {}
	var total := 0
	for cat in cats:
		left[cat] = int(quota[cat])
		total += int(quota[cat])
	seats[p] = {"setup_done": true, "basic": -1, "left": left, "current": cats[0] if not cats.is_empty() else "",
		"offers": {}, "offer": [], "picked": [], "step": 0, "total": total, "drafted_order": [], "bonus": -1}
	ensure_offer(s, p)


## True once seat `p` has drafted every card (its deck is final only when it confirms).
func complete(p: int) -> bool:
	var st: Dictionary = seats[p]
	return not st.is_empty() and int(st.get("step", 0)) >= int(st.get("total", 0))


## Applies draft command `cmd` of seat `p`: "" or why it is refused. An accepted "draft_confirm" changes nothing here:
## the series locks deck(p) in.
func command(s: Series, p: int, cmd: Dictionary) -> String:
	var st: Dictionary = seats[p]
	match String(cmd["t"]):
		"draft_category":
			var cat := String(cmd.get("category", ""))
			if int(st["left"].get(cat, 0)) <= 0:
				return "No picks left in that category."
			st["current"] = cat
			ensure_offer(s, p)
		"draft_basic":
			if int(s.cfg["draft"]["basic_copies"]) <= 0:
				return "This draft gives no basic units."
			var basic := Series.basic_for(String(cmd.get("basic_type", "")), String(cmd.get("basic_race", "")))
			if basic == -1:
				return "Choose a Type and a Race for your basic unit."
			st["basic"] = basic
		"draft_pick":
			if complete(p):
				return "Every card is drafted. Confirm your selections."
			return _pick(s, p, int(cmd.get("index", -1)))
		"draft_confirm":
			if not complete(p):
				return _unfinished(p)
			if int(s.cfg["draft"]["basic_copies"]) > 0 and int(st["basic"]) == -1:
				return "Choose your basic unit first."
		"draft_bonus":
			if not complete(p):
				return _unfinished(p)
			var id := int(cmd.get("card_id", -1))
			if id != -1 and not (id in bonus_options(s.cfg)):
				return "That card is not a draft bonus card."
			st["bonus"] = id
	return ""


func _unfinished(p: int) -> String:
	return "Draft every card first (%d of %d drafted)." % [int(seats[p]["step"]), int(seats[p]["total"])]


## Shows seat `p` the open category's offer, drawing it when it has none.
func ensure_offer(s: Series, p: int) -> void:
	var st: Dictionary = seats[p]
	var cat: String = st["current"]
	if cat == "" or int(st["left"].get(cat, 0)) <= 0:
		st["offer"] = []
		return
	if not st["offers"].has(cat):
		st["offers"][cat] = CardOffers.offer(cat, int(s.cfg["draft"]["offer"]), s.rng)
	st["offer"] = st["offers"][cat]


func _pick(s: Series, p: int, index: int) -> String:
	var st: Dictionary = seats[p]
	ensure_offer(s, p)
	if index < 0 or index >= st["offer"].size():
		return "Invalid draft choice."
	var cat: String = st["current"]
	var id: int = st["offer"][index]
	s.note("draft_pick", {"p": p, "offer": st["offer"].duplicate(), "picked": id, "category": cat, "step": st["step"]})
	st["picked"].append(id)
	if not (cat in st["drafted_order"]):
		st["drafted_order"].append(cat)
	st["step"] += 1
	st["left"][cat] = int(st["left"][cat]) - 1
	st["offers"].erase(cat)
	if int(st["left"][cat]) <= 0:
		# The category is done: the next one in display order with picks left opens.
		var open := CATEGORIES.filter(func(c): return int(st["left"].get(c, 0)) > 0)
		st["current"] = open[0] if not open.is_empty() else ""
	if complete(p):
		st["current"] = ""
		st["offer"] = []
		s.log_line("%s has drafted every card." % s.names[p])
	else:
		ensure_offer(s, p)
	return ""


## The deck seat `p` drafted: the copies of its basic unit, its picks, and the bonus card when it took one.
func deck(p: int, rules: Dictionary) -> Array:
	var st: Dictionary = seats[p]
	var out := []
	for i in int(rules["basic_copies"]):
		out.append(st["basic"])
	out.append_array(st["picked"])
	if int(st["bonus"]) != -1:
		out.append(int(st["bonus"]))
	return out


# ---------------------------------------------------------------- views

## Seat `p`'s draft as it sees it: its own state, the choices, and of the other seat only the progress. Draws nothing: the
## open category always has its offer.
func view(s: Series, p: int) -> Dictionary:
	var st: Dictionary = seats[p]
	var quota: Dictionary = s.cfg["draft"]["quota"]
	var cat: String = st["current"]
	return {"setup_done": true, "categories": categories_of(quota), "left": st["left"].duplicate(),
		"basic": Series.card_summary(st["basic"]) if st["basic"] != -1 else {},
		"basic_copies": int(s.cfg["draft"]["basic_copies"]), "basic_options": Series.basic_options(),
		"basic_types": CardDB.ELEMENTS, "basic_races": Series.basic_races(),
		"labels": LABELS.duplicate(),
		"step": st["step"], "total": st["total"], "complete": complete(p),
		"category": cat, "category_label": LABELS.get(cat, cat.capitalize()),
		"quota": quota.duplicate(),
		"composition": composition_text(quota),
		"offer": st["offer"].map(func(i): return Series.card_summary(i)),
		"picked": st["picked"].map(func(i): return Series.card_summary(i)),
		"bonus": int(st["bonus"]), "bonus_options": bonus_options(s.cfg),
		"opponent": progress(1 - p)}


## What others may see of seat `p`'s draft, {} when it does not draft.
func progress(p: int) -> Dictionary:
	var st: Dictionary = seats[p]
	if st.is_empty():
		return {}
	return {"setup_done": true, "step": st["step"], "total": st["total"], "complete": complete(p)}
