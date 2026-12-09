class_name BotCards
extends RefCounted
## L27: how the bot rates cards outside a game. Since the deck-building rework (owner, 8 Dec 2026) a
## card is judged by the deck it makes (BotDeckScore, from BotSynergy's data-derived profiles), not
## on its own; these helpers keep the small single-card questions in one place.

## Smallest Main Deck the bot thins its deck down to with "remove a card" (BotDrafter.MIN_MAIN).
const MIN_MAIN := BotDrafter.MIN_MAIN


## Worth of card `id` when it is played (BotSynergy profile value: stats plus an effect estimate).
static func rating(id: int) -> float:
	return float(BotSynergy.profile(id)["value"])


## Index of the card in `offer` that makes the best deck with the cards already held in `deck` (ties
## broken by a tiny seeded jitter).
static func best_index(offer: Array, deck: Array, rng: RandomNumberGenerator) -> int:
	var best := 0
	var best_v := -INF
	for i in offer.size():
		var v := BotDeckScore.score(deck + [int(offer[i])]) + BotDrafter.TIE * rng.randf()
		if v > best_v:
			best_v = v
			best = i
	return best


## The card id a "remove a card" reward should take out of `deck`, or -1 to keep the deck: the Main
## Deck card whose removal improves the deck score most, only while the Main Deck is larger than
## MIN_MAIN.
static func removal(deck: Array) -> int:
	var main := deck.filter(func(id): return not BotSynergy.profile(int(id))["extra"])
	if main.size() <= MIN_MAIN:
		return -1
	var base := BotDeckScore.score(deck)
	var best := -1
	var best_gain := 0.0
	var tried := {}
	for i in deck.size():
		var id := int(deck[i])
		if tried.has(id) or BotSynergy.profile(id)["extra"]:
			continue
		tried[id] = true
		var d2 := deck.duplicate()
		d2.remove_at(i)
		var g := BotDeckScore.score(d2) - base
		if g > best_gain:
			best_gain = g
			best = id
	return best
