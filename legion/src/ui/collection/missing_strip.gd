class_name MissingStrip
extends VBoxContainer
## A deck that holds cards the player does not own often enough (owner, 10 Dec 2026, evening; DeckStore.deck_problems:
## a deck saved before the collection, a copied structure deck) is incomplete: it cannot start a game until the copies
## are bought or the deck is edited. This strip says so where the deck is shown: the ember warning and INCOMPLETE with
## the copies missing; in the deck builder (under its cards) also Buy missing with the total gem price (each copy at
## its own price). Owner, 14 Dec 2026 (#15): the Decks page's preview shows the header alone ("just keep the incomplete
## text with the amount missing, they can buy missing from within the deck screen"): no list of the missing cards, no
## Buy missing there. Hidden while the deck is complete.
##
## Signals: `buy_pressed` (Buy missing).

signal buy_pressed

## The ember of the warning (the deck tiles' warning colour).
const EMBER := Color("f07a6a")

## Offer Buy missing with its price (the deck builder); false: the header alone (the Decks page, #15).
var with_buy := true
## The problems shown (DeckStore.deck_problems).
var problems: Array = []
var title_label: Label
var count_label: Label
## The price and Buy missing row (null without with_buy).
var actions: HBoxContainer
var price_tag: OwnershipUi.PriceTag
var buy_button: GiltButton


func _init(p_with_buy: bool = true) -> void:
	name = "MissingStrip"
	with_buy = p_with_buy
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var head := HBoxContainer.new()
	head.name = "Head"
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	var ic := Gilt.icon_rect("triangle-alert", 15.0, EMBER)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ic)
	title_label = Gilt.eyebrow("INCOMPLETE", 13, EMBER, 3.0)
	title_label.name = "Title"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	count_label = Gilt.body("", 14, Gilt.MUTED)
	count_label.name = "Count"
	head.add_child(count_label)
	if not with_buy:
		return
	var act := HBoxContainer.new()
	actions = act
	act.name = "Actions"
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	act.add_theme_constant_override("separation", 12)
	act.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(act)
	price_tag = OwnershipUi.PriceTag.new()
	price_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act.add_child(price_tag)
	buy_button = GiltButton.new("Buy missing", "secondary", "", 13)
	buy_button.name = "BuyMissing"
	buy_button.height = 40.0
	buy_button.pad_x = 18.0
	buy_button.set_meta(Sfx.BUTTON_META, "none")   # the purchase plays its own sound
	buy_button.pressed.connect(func(): buy_pressed.emit())
	act.add_child(buy_button)


## Shows `p` (DeckStore.deck_problems of the deck); hidden when it is empty.
func show_problems(p: Array) -> void:
	problems = p
	var n := missing_count()
	visible = n > 0
	count_label.text = "%d missing" % n
	if price_tag != null:
		price_tag.set_price(total_price())


## The copies missing in all.
func missing_count() -> int:
	var n := 0
	for e in problems:
		n += int(e["need"]) - int(e["have"])
	return n


## The gem price of every missing copy, each at its own price (a Unit's rises with every copy bought before it:
## CardCollection.buy_total), so Buy missing charges exactly this when the gems cover it.
func total_price() -> int:
	return price_of(problems)


## The gems every copy missing in `p` (DeckStore.deck_problems) costs, each at its own price (CardCollection.buy_total;
## no copy above prices().buy_max).
static func price_of(p: Array) -> int:
	var sum := 0
	for e in p:
		sum += CardCollection.buy_total(int(e["id"]), int(e["need"]) - int(e["have"]))
	return sum

