"""The campaign deck checker (tools/campaign_decks.py), on a handful of made-up cards.

Run from the repo root:  python3 -I -m unittest discover -s tools/tests -p "test_campaign_decks.py"
"""
import os
import sys
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import campaign_decks  # noqa: E402


def card(cid, into=None, came_from=None, **kw):
    return dict({"id": cid, "name": "Card %d" % cid, "category": "unit", "cost_kind": "ap", "cost": 1,
                 "transforms_into": into, "transform_options": [], "transforms_from": came_from, "disabled": False}, **kw)


def catalogue(*cards):
    return {c["id"]: c for c in cards}


def flagged(cards, *ids):
    """The ids a deck of `ids` is refused for as transformation-only."""
    deck = {"id": "t01-c1", "name": "Deck", "theme": "", "tier": 1, "kind": "combat", "main_card": ids[0],
            "main": list(ids), "extra": []}
    errors, _ = campaign_decks.check(cards, {"decks": [deck]})
    return [i for i in ids if any("(%d) is transformation-only" % i in e for e in errors)]


class TransformationOnlyTest(unittest.TestCase):
    """The game's rule (CardDB._transformation_bases): a card with a "T from" is transformation-only."""

    def test_two_cards_that_transform_into_each_other(self):
        # 1 <-> 2: only 1 has a "T from", so 2 is the form a deck may hold.
        cards = catalogue(card(1, into=2, came_from=2), card(2, into=1), card(3))
        self.assertEqual(flagged(cards, 2, 1, 3), [1])

    def test_every_later_form_of_a_chain(self):
        cards = catalogue(card(1, into=2), card(2, into=3, came_from=1), card(3, came_from=2))
        self.assertEqual(flagged(cards, 1, 2, 3), [2, 3])

    def test_each_option_of_a_card_with_several_targets(self):
        cards = catalogue(card(1, transform_options=[2, 3]), card(2, came_from=1), card(3, came_from=1))
        self.assertEqual(flagged(cards, 1, 2, 3), [2, 3])

    def test_card_data_without_t_from_uses_the_target(self):
        cards = catalogue(card(1, into=2), card(2), card(3))
        for c in cards.values():
            del c["transforms_from"]
        self.assertEqual(flagged(cards, 1, 2, 3), [2])


if __name__ == "__main__":
    unittest.main()
