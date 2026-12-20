class_name SeriesRewards
extends RefCounted
## The rewards each seat buys between games, and in a campaign room after a won fight or at a rest. Owns both seats'
## reward state and the rules of the reward commands; the Series it belongs to is passed in, holds the decks the rewards
## change, gives the prices (cfg "reward_costs"), the random numbers and the observers, and decides what follows when both
## seats are done. The state is saved with the series (Series.to_save "rewards").
##
## Commands of seat p; each costs its price in gold and is refused when the gold left does not cover it:
##   {"t": "reward_type", "category"}, then {"t": "reward_add", "index"}  Draft a card: the type (paid), then 1 of 3
##   {"t": "reward_choose", "card_id"}        Add a card from CardOffers.choose_pool()
##   {"t": "reward_duplicate", "deck_index"}  one more copy of that deck card, with its upgrades
##   {"t": "reward_upgrade", "deck_index"}, then {"t": "reward_upgrade_pick", "index"}  Upgrade a card (paid first)
##   {"t": "reward_remove", "deck_index"}     (or "card_id")
##   {"t": "reward_basic", "to_type", "to_race"}  every basic unit of the deck becomes that one
##   {"t": "reward_extra_basic"}              one more copy of the deck's basic unit
##   {"t": "reward_claim", "index"}           campaign: one of the beaten deck's cards, free, once
##   {"t": "reward_heal"}                     campaign
##   {"t": "reward_finish"}
## While an offer is open only the pick from it is accepted: it is paid for.

## The card types of Draft a card, in display order.
const TYPES := ["unit", "spell", "trap", "power", "extra"]
## Gold per reward where cfg "reward_costs" does not say. draft = Draft a card, add = Add a card, basic = Change basic
## units, extra_basic = Add a basic unit.
const COST_DEFAULTS := {"draft": 100, "add": 400, "duplicate": 200, "upgrade": 200, "remove": 100, "basic": 100, "extra_basic": 100, "heal": 300}
## The reward (its key in the costs and in a campaign room's "rewards") each paying command belongs to.
const COST_KEYS := {"reward_type": "draft", "reward_choose": "add", "reward_duplicate": "duplicate",
	"reward_upgrade": "upgrade", "reward_remove": "remove", "reward_basic": "basic", "reward_extra_basic": "extra_basic",
	"reward_heal": "heal"}
const NOT_ENOUGH_GOLD := "Not enough reward points."
## A campaign rest gives each reward once per visit ("once_each").
const ALREADY_TAKEN := "Already done at this rest."

## Per seat, {} before the first rewards:
##   left           gold left
##   done           the seat has finished
##   taken          what it took, in words
##   pending_kind   "draft" or "upgrade" while a paid offer is open, else ""; pending: whether one is
##   offer, offer_type             the cards of an open Draft a card, and their type
##   upgrade_offer, upgrade_index  the upgrades on offer, and the deck card they are for
##   spoils, spoils_taken          campaign: the cards to claim from, and whether one was
##   used           campaign: the rewards taken this visit
var seats: Array = [{}, {}]


## Opens seat `p`'s rewards with `gold` to spend.
func open(p: int, gold: int) -> void:
	seats[p] = {"left": gold, "offer": [], "done": false, "taken": [], "pending": false, "offer_type": "",
		"pending_kind": "", "upgrade_offer": [], "upgrade_index": -1}


## Opens a campaign room's rewards: the player's (seat 0) with `gold`; the enemy takes none.
func open_room(gold: int) -> void:
	open(0, gold)
	open(1, 0)
	seats[1]["done"] = true


## Ends seat `p`'s rewards now. An open offer is dropped; its price stays paid.
func close(p: int) -> void:
	var r: Dictionary = seats[p]
	r.merge({"offer": [], "upgrade_offer": [], "upgrade_index": -1, "pending_kind": "", "offer_type": "", "pending": false,
		"done": true}, true)


## True when neither seat has anything left to choose.
func all_done() -> bool:
	return seats[0]["done"] and seats[1]["done"]


## Takes the state of a save: JSON numbers are ints again, and what older releases did not write is filled in.
func restore(saved: Array) -> void:
	seats = saved
	for r: Dictionary in seats:
		if r.is_empty():
			continue
		r["left"] = int(r["left"])
		r["offer"] = r["offer"].map(func(i): return int(i))
		r["pending_kind"] = _pending_kind(r)
		r["upgrade_offer"] = r.get("upgrade_offer", []).map(func(k): return String(k))
		r["upgrade_index"] = int(r.get("upgrade_index", -1))
		r["pending"] = r["pending_kind"] != ""


## The kind of the open offer of state `r`. A save from before upgrades has only "pending": a card offer.
static func _pending_kind(r: Dictionary) -> String:
	return String(r.get("pending_kind", "draft" if bool(r.get("pending", false)) else ""))


## The gold each reward costs with series settings `cfg`.
static func costs(cfg: Dictionary) -> Dictionary:
	var out := COST_DEFAULTS.duplicate()
	var c: Variant = cfg.get("reward_costs", {})
	if c is Dictionary:
		for k in out:
			if c.has(k) and (c[k] is int or c[k] is float):
				out[k] = maxi(0, int(c[k]))
	return out


## The campaign reward command `t` belongs to, "" for the commands every room allows (taking from an offer, finishing).
static func campaign_reward_of(t: String) -> String:
	if t in ["reward_add", "reward_upgrade_pick", "reward_finish"]:
		return ""
	if t == "reward_claim":
		return "claim"
	return String(COST_KEYS.get(t, t))


# ---------------------------------------------------------------- commands

## Applies reward command `cmd` of seat `p`: "" or why it is refused (nothing is then paid or changed).
func command(s: Series, p: int, cmd: Dictionary) -> String:
	var r: Dictionary = seats[p]
	if r["done"]:
		return "You have finished choosing rewards."
	var t: String = cmd.get("t", "")
	var kind := _pending_kind(r)
	if kind == "draft" and t != "reward_add":
		return "Pick one of the offered cards first."
	if kind == "upgrade" and t != "reward_upgrade_pick":
		return "Pick one of the offered upgrades first."
	var once := ""   # the reward a rest gives only once
	if s.is_campaign():
		var key := campaign_reward_of(t)
		var offered: Array = s.campaign.get("rewards", [])
		if key != "" and not (key in offered):
			return "That reward is not offered here."
		if key != "" and bool(s.campaign.get("once_each", false)):
			once = key
			if once in r.get("used", []):
				return ALREADY_TAKEN
	var cost := 0
	if COST_KEYS.has(t):
		cost = int(costs(s.cfg)[COST_KEYS[t]])
		if cost > int(r["left"]):
			return NOT_ENOUGH_GOLD
	var noted := cmd.duplicate(true)
	var err := _apply(s, p, t, cmd, noted)
	if err != "":
		return err
	if once != "":
		r["used"] = (r.get("used", []) as Array) + [once]
	r["left"] = int(r["left"]) - cost
	r["pending"] = String(r["pending_kind"]) != ""
	if s.is_campaign():
		s.campaign_gold = int(r["left"])   # what is left carries on to the next room
		if r["done"]:
			s.log_line("%s leaves the rewards." % s.names[p])
	elif r["left"] <= 0 and not r["pending"]:
		r["done"] = true
		s.log_line("%s finishes choosing rewards." % s.names[p])
	s.note("reward", {"p": p, "t": t, "cmd": noted, "offer": r["offer"].duplicate(), "deck": s.decks[p].duplicate(), "done": r["done"]})
	return ""


## What command `t` does, its price aside. `noted` is the copy of the command the observers get.
func _apply(s: Series, p: int, t: String, cmd: Dictionary, noted: Dictionary) -> String:
	var r: Dictionary = seats[p]
	var deck: Array = s.decks[p]
	var upgrades: Array = s.deck_upgrades[p]
	var kind := _pending_kind(r)
	match t:
		"reward_type":
			var cat: String = String(cmd.get("category", ""))
			if not (cat in TYPES) or CardOffers.pool(cat).is_empty():
				return "Choose a card type."
			r["offer"] = CardOffers.offer(cat, int(s.cfg["reward_add_offer_count"]), s.rng)
			r["pending_kind"] = "draft"
			r["offer_type"] = cat
		"reward_claim":
			var spoils: Array = r.get("spoils", [])
			if spoils.is_empty() or bool(r.get("spoils_taken", false)):
				return "There is no reward to claim."
			var i := int(cmd.get("index", -1))
			if i < 0 or i >= spoils.size():
				return "Invalid card choice."
			s.append_card(p, int(spoils[i]))
			r["taken"].append("Claimed %s" % _name(spoils[i]))
			r["spoils_taken"] = true
		"reward_add":
			if kind != "draft":
				return "Choose a card type first."
			var i := int(cmd.get("index", -1))
			if i < 0 or i >= r["offer"].size():
				return "Invalid card choice."
			var id: int = r["offer"][i]
			s.append_card(p, id)
			r["taken"].append("Drafted %s" % _name(id))
			r["offer"] = []
			r["pending_kind"] = ""
			r["offer_type"] = ""
		"reward_choose":
			var id := int(cmd.get("card_id", -1))
			if not (id in CardOffers.choose_pool()):
				return "That card cannot be added."
			s.append_card(p, id)
			r["taken"].append("Added %s" % _name(id))
		"reward_duplicate":
			var i := _deck_index(deck, cmd)
			if i == -1:
				return "Choose a card in your deck."
			s.append_card(p, int(deck[i]), upgrades[i])
			var names: Array = (upgrades.back() as Array).map(func(k): return CardUpgrades.display_name(String(k)))
			r["taken"].append("Duplicated %s" % _name(deck[i]) + (": " + ", ".join(names) if not names.is_empty() else ""))
		"reward_upgrade":
			var i := _deck_index(deck, cmd)
			if i == -1:
				return "Choose a card in your deck."
			var can := CardUpgrades.available(int(deck[i]), upgrades[i], s.is_campaign())
			if can.is_empty():
				return "That card has every upgrade it can have."
			r["upgrade_offer"] = CardOffers.draw(can, CardUpgrades.offer_count(), s.rng)
			r["upgrade_index"] = i
			r["pending_kind"] = "upgrade"
		"reward_upgrade_pick":
			if kind != "upgrade":
				return "Choose a card to upgrade first."
			var i := int(cmd.get("index", -1))
			if i < 0 or i >= r["upgrade_offer"].size():
				return "Invalid upgrade choice."
			var key := String(r["upgrade_offer"][i])
			var at := int(r["upgrade_index"])
			var id := int(deck[at])
			upgrades[at] = CardUpgrades.normalise(id, upgrades[at] + [key])
			r["taken"].append("Upgraded %s: %s" % [_name(id), CardUpgrades.display_name(key)])
			r["upgrade_offer"] = []
			r["upgrade_index"] = -1
			r["pending_kind"] = ""
		"reward_remove":
			var i := _deck_index(deck, cmd) if cmd.has("deck_index") else _plain_copy(deck, upgrades, int(cmd.get("card_id", -1)))
			if i == -1:
				return "That card is not in your deck."
			if deck.size() <= 1:
				return "Your deck cannot be empty."
			var id := int(deck[i])
			noted["card_id"] = id   # the observers learn the card whichever way it was named
			deck.remove_at(i)
			upgrades.remove_at(i)
			r["taken"].append("Removed %s" % _name(id))
		"reward_basic":
			return _change_basics(s, p, cmd)
		"reward_extra_basic":
			var id := Series.deck_basic(deck)
			if id == -1:
				return "You have no basic units to add another of."
			s.append_card(p, id)
			r["taken"].append("Added another %s" % Series.basic_label(id))
		"reward_heal":
			if not s.is_campaign():
				return "Choose a reward."
			var top := int(s.campaign["max_hp"])
			if s.campaign_hp >= top:
				return "You are at full HP."
			var before := s.campaign_hp
			s.campaign_hp = mini(top, before + int(s.campaign["heal"]))
			r["taken"].append("Healed %d" % (s.campaign_hp - before))
		"reward_finish":
			if s.is_campaign():
				r["done"] = true
			else:
				r["left"] = 0
		_:
			return "Choose a reward."
	return ""


static func _name(id: int) -> String:
	return String(CardDB.get_def(id)["name"])


## The command's `deck_index` when it names a copy in `deck`, else -1.
static func _deck_index(deck: Array, cmd: Dictionary) -> int:
	var raw: Variant = cmd.get("deck_index", -1)
	if not (raw is int or raw is float):
		return -1
	var i := int(raw)
	return i if i >= 0 and i < deck.size() else -1


## The copy of card `id` a removal by id takes: the first one without upgrades, else the first; -1 when there is none.
static func _plain_copy(deck: Array, upgrades: Array, id: int) -> int:
	for i in deck.size():
		if int(deck[i]) == id and upgrades[i].is_empty():
			return i
	return deck.find(id)


## Change basic units: every basic unit of seat `p`'s deck becomes the one with the command's "to_type" and "to_race".
## Without a Race it keeps that of the unit "from_id", else of the deck's first basic unit. A change that would alter
## nothing is refused.
func _change_basics(s: Series, p: int, cmd: Dictionary) -> String:
	var deck: Array = s.decks[p]
	var at := range(deck.size()).filter(func(i): return _is_basic(deck[i]))
	if at.is_empty():
		return "You have no basic units to change."
	var race := String(cmd.get("to_race", ""))
	if race == "":
		var from_id := int(cmd.get("from_id", -1))
		race = String(CardDB.get_def(from_id if from_id in deck and _is_basic(from_id) else deck[at[0]])["race"])
	var to_id := Series.basic_for(String(cmd.get("to_type", "")), race)
	if to_id == -1:
		return "Choose a Type and a Race for your basic units."
	if at.all(func(i): return deck[i] == to_id):
		return "Your basic units are already %s. Choose a different Type or Race." % Series.basic_label(to_id)
	for i in at:
		deck[i] = to_id
	seats[p]["taken"].append("Changed %d basic unit%s to %s" % [at.size(), "" if at.size() == 1 else "s", Series.basic_label(to_id)])
	s.log_line("%s changes their basic units to %s." % [s.names[p], Series.basic_label(to_id)])
	return ""


static func _is_basic(id: int) -> bool:
	return CardDB.get_def(id)["category"] == "basic_unit"


# ---------------------------------------------------------------- views

## Seat `p`'s rewards as it sees them; of the other seat only whether it is done.
func view(s: Series, p: int) -> Dictionary:
	var r: Dictionary = seats[p]
	var v := {"left": r["left"], "done": r["done"], "taken": r["taken"].duplicate(),
		"offer": r["offer"].map(func(i): return Series.card_summary(i)), "pending": r["pending"],
		"offer_type": r.get("offer_type", ""), "types": TYPES.filter(func(cat): return not CardOffers.pool(cat).is_empty()),
		"opponent_done": seats[1 - p]["done"], "basic_types": CardDB.ELEMENTS, "basic_races": Series.basic_races(),
		"basic_options": Series.basic_options(),
		"costs": costs(s.cfg), "choose_ids": CardOffers.choose_pool(), "pending_kind": String(r["pending_kind"]),
		"upgrade_offer": r["upgrade_offer"].map(func(k): return CardUpgrades.info(String(k))),
		"upgrade_index": int(r["upgrade_index"])}
	if s.is_campaign():
		v["kinds"] = (s.campaign.get("rewards", []) as Array).duplicate()
		v["spoils"] = (r.get("spoils", []) as Array).map(func(i): return Series.card_summary(int(i)))
		v["spoils_taken"] = bool(r.get("spoils_taken", false))
		v["hp"] = s.campaign_hp
		v["max_hp"] = int(s.campaign["max_hp"])
		v["heal"] = int(s.campaign["heal"])
		v["room"] = String(s.campaign.get("room_kind", ""))
		v["used"] = (r.get("used", []) as Array).duplicate()
	return v
