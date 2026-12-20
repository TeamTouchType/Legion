extends RefCounted
## FROZEN COPY of BotDrafter as of 8 Dec 2026 (bot v1, before the look-ahead rework), for the bot arena only.
## Never shipped (tests/ is excluded from export) and never edited: the baseline the new bot is measured against.
const V1Cards = preload("res://tests/perf/bot_baseline_v1/v1_bot_cards.gd")
const V1Brain = preload("res://tests/perf/bot_baseline_v1/v1_bot_brain.gd")
## The bot's choices outside a game: deck choice, draft picks, draft bonus, rewards and who goes
## first. Split out of V1Brain (8 Dec 2026) so the play logic and the deck building can grow apart.

## Seat this drafter builds for.
var me: int = 1
## Random source (the brain's, so a seeded bot stays deterministic).
var rng: RandomNumberGenerator


func _init(seat: int = 1, random: RandomNumberGenerator = null) -> void:
	me = seat
	rng = random if random != null else RandomNumberGenerator.new()


## Command for a non-game series stage (deck choice, draft, rewards, first player), or {}.
func series_command(s: Series) -> Dictionary:
	match s.stage:
		Series.STAGE_DECKS:
			if s.deck_ready[me]:
				return {}
			if s.cfg["deck_mode"] == "draft":
				# The bot keeps the default basic unit and drafts the open category each time; J30:
				# once every card is drafted it confirms at once.
				if s.draft_complete(me):
					# Rewards v2: take a draft bonus card first (once), then confirm.
					var opts: Array = s.draft_bonus_options()
					if int(s.draft[me].get("bonus", -1)) == -1 and not opts.is_empty():
						return {"t": "draft_bonus", "card_id": V1Cards.draft_bonus(opts, s.draft[me]["picked"])}
					# Rule change of 8 Dec 2026 (not a change of the frozen bot): the basic unit starts unchosen; take the old default.
					if int(s.draft[me]["basic"]) == -1:
						var bd := CardDB.get_def(Series.default_basic())
						return {"t": "draft_basic", "basic_type": String(bd["type"]), "basic_race": String(bd["race"])}
					return {"t": "draft_confirm"}
				s.drafting.ensure_offer(s, me)
				return {"t": "draft_pick", "index": V1Cards.best_index(s.draft[me]["offer"], s.draft[me]["picked"], rng)}
			if s.bot_deck_pick():
				return {}   # J24: the player chooses this seat's deck (LocalHost "bot_deck")
			return {"t": "pick_starter", "index": rng.randi_range(0, s.starters.size() - 1)}   # random deck
		Series.STAGE_REWARDS:
			var r: Dictionary = s.rewards[me]
			if r["done"]:
				return {}
			return _reward_command(s, r)
		Series.STAGE_FIRST:
			# G05: choose (when the bot lost), then press Start next duel at once, so the bot
			# never keeps the player waiting. It goes first itself (L27 arena: neither seat has a
			# real edge between equal bots, and this bot does better going first).
			if s.last_loser == me and not s.first_chosen:
				return {"t": "first_player", "who": me}
			if not s.duel_ready[me]:
				return {"t": "start_duel"}
	return {}


## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): the bot's next reward.
## It answers a pending offer; with enough points it Upgrades its best card, Adds a strong card or
## Duplicates its best card (chosen with its own seeded rng); otherwise the older behaviour (thin a
## weak card on even points, else Draft a card). It never asks for a reward it cannot afford.
func _reward_command(s: Series, r: Dictionary) -> Dictionary:
	var kind := String(r.get("pending_kind", "draft" if r.get("pending", false) else ""))
	if kind == "draft":
		return {"t": "reward_add", "index": V1Cards.best_index(r["offer"], s.decks[me], rng)}
	if kind == "upgrade":
		return {"t": "reward_upgrade_pick", "index": V1Cards.best_upgrade(r["upgrade_offer"])}
	var costs: Dictionary = s.reward_costs()
	var left := int(r["left"])
	var deck: Array = s.decks[me]
	var options := []
	var up := upgrade_target(deck, s.deck_upgrades[me])
	if up != -1 and left >= int(costs["upgrade"]):
		options.append({"t": "reward_upgrade", "deck_index": up})
	if left >= int(costs["add"]):
		var pick := V1Cards.choose_card(CardOffers.choose_pool(), deck, rng)
		if pick != -1:
			options.append({"t": "reward_choose", "card_id": pick})
	var dup := V1Cards.best_copy(deck)
	if dup != -1 and left >= int(costs["duplicate"]):
		options.append({"t": "reward_duplicate", "deck_index": dup})
	if not options.is_empty():
		return options[rng.randi_range(0, options.size() - 1)]
	var cut := V1Cards.removal(deck)
	if cut != -1 and left % 2 == 0 and left >= int(costs["remove"]):
		return {"t": "reward_remove", "deck_index": _plain_index(deck, s.deck_upgrades[me], cut)}
	if left >= int(costs["draft"]):
		return {"t": "reward_type", "category": V1Cards.reward_category(deck, rng)}
	return {"t": "reward_finish"}


## Rewards v2: the deck index of the best-rated card (V1Cards.rating) that can still gain an upgrade,
## preferring copies with fewer upgrades; -1 when none can. Basic units are only chosen when nothing
## else can be upgraded.
static func upgrade_target(deck: Array, ups: Array) -> int:
	var best := -1
	var best_v := -INF
	for i in deck.size():
		var id := int(deck[i])
		var have: Array = ups[i] if i < ups.size() else []
		if CardUpgrades.available(id, have).is_empty():
			continue
		var v := V1Cards.rating(id) - 4.0 * float(have.size())
		if String(CardDB.get_def(id)["category"]) == "basic_unit":
			v -= 100.0
		if v > best_v:
			best_v = v
			best = i
	return best


## The index of a copy of `id` without upgrades (else the first copy).
static func _plain_index(deck: Array, ups: Array, id: int) -> int:
	for i in deck.size():
		if int(deck[i]) == id and (i >= ups.size() or ups[i].is_empty()):
			return i
	return deck.find(id)
