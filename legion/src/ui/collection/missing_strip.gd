class_name MissingStrip
extends VBoxContainer
## A deck that holds cards the player does not own often enough (owner, 10 Dec 2026, evening; DeckStore.deck_problems:
## a deck saved before the collection, a copied structure deck) is incomplete: it cannot start a game until the copies
## are bought or the deck is edited. This strip says so where the deck is shown (the deck builder under its cards, the
## Decks page's preview): the ember warning and INCOMPLETE with the copies missing, optionally each card missing (its
## name, the copies it lacks and its own buy chip), and Buy missing with the total gem price. Hidden while the deck is
## complete.
##
## Signals: `buy_pressed` (Buy missing), `buy_one(id)` (a card's chip).

signal buy_pressed
signal buy_one(id: int)

## The ember of the warning (the deck tiles' warning colour).
const EMBER := Color("f07a6a")
## Most cards listed (the rest are summed up in one line).
const MAX_ROWS := 4

## List each missing card (the Decks page's preview); false: the header and the button only (the deck builder).
var with_list := false
## The problems shown (DeckStore.deck_problems).
var problems: Array = []
var title_label: Label
var count_label: Label
var list: VBoxContainer
var price_tag: OwnershipUi.PriceTag
var buy_button: GiltButton


func _init(p_with_list: bool = false) -> void:
	name = "MissingStrip"
	with_list = p_with_list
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
	list = VBoxContainer.new()
	list.name = "Missing"
	list.add_theme_constant_override("separation", 4)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.visible = with_list
	add_child(list)
	var act := HBoxContainer.new()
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
	price_tag.price = n * OwnershipUi.price()
	price_tag.custom_minimum_size.x = 0
	var f := Gilt.heading_font(1.5, 700)
	price_tag.custom_minimum_size.x = OwnershipUi.PriceTag.PX + 8.0 + f.get_string_size(str(price_tag.price), \
		HORIZONTAL_ALIGNMENT_LEFT, -1, OwnershipUi.PriceTag.FONT_PX).x + 4.0
	price_tag.queue_redraw()
	if not with_list:
		return
	for c in list.get_children():
		c.queue_free()
	for i in mini(p.size(), MAX_ROWS):
		list.add_child(_row(p[i]))
	if p.size() > MAX_ROWS:
		var more := Gilt.body("+%d more" % (p.size() - MAX_ROWS), 13, Gilt.DIM)
		more.name = "More"
		list.add_child(more)


## The copies missing in all.
func missing_count() -> int:
	var n := 0
	for e in problems:
		n += int(e["need"]) - int(e["have"])
	return n


## The gem price of every missing copy.
func total_price() -> int:
	return missing_count() * OwnershipUi.price()


## One missing card: its name, the copies it lacks and its buy chip.
func _row(e: Dictionary) -> Control:
	var r := HBoxContainer.new()
	r.name = "Row%d" % int(e["id"])
	r.add_theme_constant_override("separation", 8)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Gilt.body(String(e["name"]), 14, Gilt.PARCH)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(nm)
	var k := Gilt.body("×%d" % (int(e["need"]) - int(e["have"])), 14, EMBER)
	k.name = "Lacks"
	r.add_child(k)
	var chip := OwnershipUi.BuyChip.new(int(e["have"]) > 0)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var id := int(e["id"])
	chip.pressed.connect(func(): buy_one.emit(id))
	r.add_child(chip)
	return r
