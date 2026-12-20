class_name RewardRules
extends RefCounted
## What the rewards between games offer and cost, read from the rewards view the authority sends: which rewards are
## listed, which can be taken now, which one opens, how the deck is grouped for a picker and what a chosen reward's line
## says. Pure: no screen, no state (GameRewardPanels draws it, RestSiteView uses it for the campaign's rest).

## The rewards in list order: [key, name, Lucide icon]. Draft, Remove, Duplicate,
## Upgrade, Add; then the basic-unit rewards (BASIC_REWARDS) under their own section.
const REWARDS := [
	["claim", "Claim reward", "gift"],
	["draft", "Draft a card", "layers"],
	["remove", "Remove a card", "scissors"],
	["duplicate", "Duplicate a card", "copy"],
	["upgrade", "Upgrade a card", "circle-arrow-up"],
	["add", "Add a card", "plus"],
	["basic", "Change basic units", "refresh-cw"],
	["extra_basic", "Add a basic unit", "user-plus"],
	["heal", "Heal", "heart"],
]
const BASIC_REWARDS := ["basic", "extra_basic"]
## Rewards only a campaign room offers: Claim reward (a won fight) and Heal (a rest).
const CAMPAIGN_ONLY := ["claim", "heal"]
## Costs used when the view carries none (an older host): the spec's defaults.
const DEFAULT_COSTS := Series.REWARD_COST_DEFAULTS
## Reward colours: [fill top, fill bottom, rim, text]. The Gilt rows are dark and gold; the reward's colour lives on
## in its glyph (the rim) and its chosen-reward chip.
const PALETTE := {
	"claim": [Color("8a6a2a"), Color("5f4718"), Color("e8c472"), Color("fff6e0")],
	"draft": [Color("2e6b40"), Color("1f4a2c"), Color("6fd38a"), Color("eef7ee")],
	"add": [Color("a07a1e"), Color("715412"), Color("f0cf7a"), Color("fff8e8")],
	"duplicate": [Color("2d62ad"), Color("1f467f"), Color("7db4ff"), Color("eef4ff")],
	"upgrade": [Color("2c2c30"), Color("1c1c1f"), Color("9a9aa3"), Color("f2f2f4")],
	"remove": [Color("8a2e2a"), Color("5f1d1b"), Color("e8605a"), Color("fff0ee")],
	"basic": [Color("5f5f64"), Color("444448"), Color("b4b4ba"), Color("f4f4f6")],
	"extra_basic": [Color("7f7c76"), Color("62605b"), Color("dcd8d0"), Color("fbfaf8")],
	"heal": [Color("8a2e3e"), Color("5f1d2a"), Color("f07a8a"), Color("fff0f2")],
}
static var _per_game := -1


## Cost of reward `key` in rewards view `r` (its `costs`, else DEFAULT_COSTS).
static func cost_of(key: String, r: Dictionary) -> int:
	if key == "claim":
		return 0   # Claim reward is free : no cost shown
	var costs: Dictionary = r.get("costs", {})
	return int(costs.get(key, DEFAULT_COSTS.get(key, 1)))


## True when the view comes from an authority that knows rewards v2 (it sends `costs`).
static func v2(r: Dictionary) -> bool:
	return r.has("costs")


## The kind of offer waiting to be picked: "draft" (three cards), "upgrade" (three upgrades) or "".
static func pending_kind(r: Dictionary) -> String:
	var k := String(r.get("pending_kind", ""))
	if k != "":
		return k
	return "draft" if bool(r.get("pending", false)) else ""


## The rewards listed for view `r`, in list order: a campaign room's own (`kinds`: a fight Claim reward, Draft and
## Remove, a rest Duplicate, Upgrade and Heal), else every reward but the campaign's own (CAMPAIGN_ONLY).
static func rewards_shown(r: Dictionary) -> Array:
	if r.has("kinds"):
		var kinds: Array = r["kinds"]
		return REWARDS.filter(func(rw): return String(rw[0]) in kinds)
	return REWARDS.filter(func(rw): return not (String(rw[0]) in CAMPAIGN_ONLY))


## True when reward `key` has something to apply to in deck `deck` (card summaries) for view `r`.
static func applicable(key: String, r: Dictionary, deck: Array) -> bool:
	match key:
		"heal": return int(r.get("hp", 0)) < int(r.get("max_hp", 0))
		"claim": return not (r.get("spoils", []) as Array).is_empty() and not bool(r.get("spoils_taken", false))
		"draft": return not (r.get("types", []) as Array).is_empty()
		"add": return v2(r) and not (r.get("choose_ids", []) as Array).is_empty()
		"duplicate": return v2(r) and not deck.is_empty()
		"upgrade":
			if not v2(r):
				return false
			for c in deck:
				if bool(c.get("upgradable", CardStamps.can_upgrade(String(c.get("category", "")), c.get("upgrades", [])))):
					return true
			return false
		"remove": return deck.size() > 1
		"basic", "extra_basic": return deck.any(func(c): return String(c.get("category", "")) == "basic_unit")
	return false


## True when reward `key` can be taken now: affordable, applicable and no offer pending.
static func available(key: String, r: Dictionary, deck: Array) -> bool:
	return pending_kind(r) == "" and cost_of(key, r) <= int(r.get("left", 0)) and applicable(key, r, deck)


## True when a campaign room's rewards have nothing left to take: the screen then shows the finished rewards, as a
## series does once its points are spent, with Continue.
static func nothing_left(r: Dictionary, deck: Array) -> bool:
	if not r.has("kinds") or bool(r.get("done", false)) or pending_kind(r) != "":
		return false
	for rw in rewards_shown(r):
		if available(String(rw[0]), r, deck):
			return false
	return true


## True when a campaign room's rewards go straight to the map: nothing left to take (nothing_left: no free Claim
## reward left and every paid reward costs more than the gold left, or has nothing to apply to) and no offer waiting.
static func skip_to_map(r: Dictionary, deck: Array) -> bool:
	# A rest site always shows: its medallions, locked or spent, and Finish.
	return r.has("kinds") and String(r.get("room", "")) != "rest" and nothing_left(r, deck)


## The reward the centre shows: the pending offer's, else `want` when it can be taken, else the first
## reward that can ("" when none can).
static func effective_mode(want: String, r: Dictionary, deck: Array) -> String:
	var pk := pending_kind(r)
	if pk != "":
		return pk
	if want != "" and available(want, r, deck):
		return want
	for rw in rewards_shown(r):
		if available(String(rw[0]), r, deck):
			return String(rw[0])
	return want


## The deck's copies grouped for a picker: one entry per card and set of upgrades, in catalogue order, plainer copies
## first: [{"key", "deck_index" (its first copy), "id", "upgrades" (keys in data order), "count", "card"}].
## A deck entry without `deck_index` (an older host) takes its position in the list.
static func deck_groups(deck: Array) -> Array:
	var out: Array = []
	var at := {}
	for i in deck.size():
		var c: Dictionary = deck[i]
		var ups: Array = CardStamps.entries({"upgrades": c.get("upgrades", [])}).map(func(e): return String(e["key"]))
		var k := "%d|%s" % [int(c["id"]), ",".join(ups)]
		if at.has(k):
			out[at[k]]["count"] += 1
			continue
		at[k] = out.size()
		out.append({"key": k, "deck_index": int(c.get("deck_index", i)), "id": int(c["id"]), "upgrades": ups, "count": 1, "card": c})
	var rank := {}
	var ids := CardDB.sort_ids(out.map(func(g): return int(g["id"])))
	for i in ids.size():
		if not rank.has(int(ids[i])):
			rank[int(ids[i])] = i
	out.sort_custom(func(a, b):
		if a["id"] != b["id"]:
			return rank[a["id"]] < rank[b["id"]]
		return (a["upgrades"] as Array).size() < (b["upgrades"] as Array).size())
	return out


## What one entry of the view's `taken` list is: {kind, verb, detail, icon, color}.
static func reward_kind(text: String) -> Dictionary:
	var kinds := [["Added another ", "extra_basic"], ["Drafted ", "draft"], ["Added ", "add"], ["Duplicated ", "duplicate"],
		["Upgraded ", "upgrade"], ["Removed ", "remove"], ["Changed ", "basic"], ["Claimed ", "claim"]]
	for k in kinds:
		var pre := String(k[0])
		if text.begins_with(pre):
			var key := String(k[1])
			return {"kind": key, "verb": pre.strip_edges(), "detail": text.substr(pre.length()), "icon": icon_of(key), "color": (PALETTE[key][2] as Color)}
	return {"kind": "other", "verb": "", "detail": text, "icon": "plus", "color": Gilt.MUTED}


## The Lucide icon of reward `key`.
static func icon_of(key: String) -> String:
	for rw in REWARDS:
		if rw[0] == key:
			return String(rw[2])
	return "plus"


## The list name of reward `key`.
static func title_of(key: String) -> String:
	for rw in REWARDS:
		if rw[0] == key:
			return String(rw[1])
	return key


## Signature of an offer: which cards, and how many picks are left (a new offer differs).
static func offer_sig(r: Dictionary) -> int:
	return hash([r.get("offer", []), r.get("left", 0), r.get("taken", []).size()])


## Signature of an upgrade roll: the copy, the upgrades offered and the rewards taken so far.
static func upgrade_sig(r: Dictionary) -> int:
	return hash([r.get("upgrade_index", -1), r.get("upgrade_offer", []), r.get("taken", []).size()])


## The points each player gets per game (the view's `total` when sent, else data/mode_config.json
## `rewards_per_game`): the gems drawn, spent ones dark.
static func points_per_game(r: Dictionary) -> int:
	if r.has("total"):
		return int(r["total"])
	if _per_game < 0:
		var cfg = Series.load_mode_config()
		_per_game = int(cfg.get("rewards_per_game", 400)) if cfg is Dictionary else 400
	return _per_game
