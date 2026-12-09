extends RefCounted
## Draft helpers for tests (owner, 8 Dec 2026: the draft's basic unit starts unchosen and
## `draft_confirm` is refused until one is chosen with `draft_basic`).
## Use with `const DraftHelper := preload("res://tests/helpers/draft_helper.gd")`.


## The Type and Race of Series.default_basic() (Basic Mage, Water): the basic unit a draft
## preselected before 8 Dec 2026, so tests written against it keep their decks.
static func default_basic_cmd() -> Dictionary:
	var d := CardDB.get_def(Series.default_basic())
	return {"t": "draft_basic", "basic_type": String(d["type"]), "basic_race": String(d["race"])}


## Seat p chooses the default basic unit; returns the series' answer ("" when accepted).
static func choose_basic(s: Series, p: int) -> String:
	return s.submit(p, default_basic_cmd())


## Seat p confirms its draft, first choosing the default basic unit when none is chosen yet.
## Returns the answer to `draft_confirm` ("" when accepted).
static func confirm(s: Series, p: int) -> String:
	if int(s.draft[p].get("basic", -1)) == -1 and int(s.cfg["draft"]["basic_copies"]) > 0:
		var e := choose_basic(s, p)
		if e != "":
			return e
	return s.submit(p, {"t": "draft_confirm"})
