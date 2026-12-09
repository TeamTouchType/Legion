class_name SaveDeckButton
extends GiltButton
## "Save deck" on the end of a draft series or a campaign run (owner, 9 Dec 2026, batch 4: "after a draft game or
## campaign, you should be able to save your deck as a custom deck on the final victory/defeat screen"). Saves the
## deck's cards (main and Extra) as a new custom deck named `base_name` ("Draft deck", "Campaign deck"; " 2", " 3" ...
## when taken: DeckListScreen.free_name), then reads "Saved" with a check and cannot be pressed again. The deck can be
## renamed in the Collection. A campaign deck's card upgrades are not part of a custom deck (decks hold card ids).

## Emitted after the deck was saved, with its name.
signal saved(deck_name: String)

var cards: Array = []
var base_name := "Deck"
## The name the deck was saved under ("" until saved).
var saved_name := ""


func _init(p_cards: Array = [], p_base_name: String = "Deck") -> void:
	super("Save deck", "secondary", "layers")
	name = "SaveDeck"
	cards = p_cards.map(func(i): return int(i))
	base_name = p_base_name
	pressed.connect(save)


## Saves the deck (once). False when it was already saved or holds no cards.
func save() -> bool:
	if saved_name != "" or cards.is_empty():
		return false
	saved_name = DeckListScreen.free_name(base_name)
	DeckStore.save_deck(saved_name, cards, "")
	Sfx.play("confirm")
	text = "Saved"
	icon_name = "check"
	disabled = true
	saved.emit(saved_name)
	return true
