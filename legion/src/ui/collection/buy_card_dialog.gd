class_name BuyCardDialog
extends ConfirmDialog
## "Buy this card" (owner, 11 Dec 2026: "In the card list clicking on a locked card should bring up a modal confirming
## that you want to "buy this card" with the gem price ... unlock behaviour should be the same on deck builder"). The
## game's one confirmation dialog (ConfirmDialog on the Gilt modal) with the card itself standing in the body and its
## gem price under it (OwnershipUi.PriceTag of this copy, CardCollection.buy_price: a Unit's rises by the step for
## every copy owned; the gem and the number, in ember red when the gems are short), then
## Cancel / Buy. Buy is the gold primary; without the gems for a copy it stays enabled and its purchase asks "Not enough
## gems" (GemShortDialog, owner 14 Dec 2026, #13); any other block disables it with the reason as its tooltip.
## Cancel holds the keyboard focus (gems are spent on a deliberate choice, never on a stray Enter). Buy closes the
## dialog and runs the caller's purchase (OwnershipUi.buy: the card_buy sound, the gems flying to the card, the lock
## lifting), so the dialog itself never touches the collection.
## Later on 11 Dec 2026 the owner dropped the confirm for unlocking ("just unlock it with one click"): it now opens
## only for the deck builder's "Buy another copy" (a further copy of an owned card, whose price rises for a Unit).
##
##   BuyCardDialog.open_for(self, id, func(): buy_card(id), "Collection")
##
## The deck builder opens it for a locked card and when an add is refused because every owned copy is already in
## the deck (`another`: the title reads "Buy another copy").

const TITLE := "Buy this card"
const TITLE_MORE := "Buy another copy"
const BUY := "Buy"
const CANCEL := "Cancel"
## The card shown (the Gilt card's 2:3).
const CARD := Vector2(208, 312)
## Gap between the card and the price, and how far below its place the card starts its rise in.
const PRICE_GAP := 14.0
const RISE := 14.0

## The card being bought.
var card_id := -1
## The card standing in the body.
var card_widget: CardWidget
## The gem price under it.
var price_tag: OwnershipUi.PriceTag
## The Buy choice (disabled only when the card can't be bought at all).
var buy_button: BaseButton
## The Cancel choice (holds the focus).
var cancel_button: BaseButton


## Opens the dialog for card `id` over `parent` (full rect, the confirm dialogs' layer). `on_buy` runs when Buy is
## pressed (after the dialog closes). `another`: one more copy of a card already owned ("Buy another copy").
## `tag` is the eyebrow ("Collection", "Deck builder"). Returns null for an unknown card.
static func open_for(parent: Node, id: int, on_buy: Callable, tag: String = "Collection",
		another: bool = false) -> BuyCardDialog:
	if not CardDB.has(id):
		return null
	var d := BuyCardDialog.new()
	d.card_id = id
	d._build(tag, TITLE_MORE if another else TITLE, "",
		[ConfirmDialog.choice(BUY, on_buy, "primary"), ConfirmDialog.choice(CANCEL)])
	d.name = "BuyCardDialog"
	d._add_card()
	parent.add_child(d)
	d.modal.open(d)
	d._rise_in()
	return d


## The reason a purchase would be refused ("" when none; Buy is disabled only for a reason other than the gems).
func block_reason() -> String:
	return CardCollection.buy_block_reason(card_id)


func _add_card() -> void:
	var col := VBoxContainer.new()
	col.name = "BuyCard"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", int(PRICE_GAP))
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.body.add_child(col)
	var holder := CenterContainer.new()
	holder.name = "CardHolder"
	holder.custom_minimum_size = CARD
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(holder)
	var view := OwnershipUi.bordered_view(MatchView.summary_view(Series.card_summary(card_id)), card_id)
	card_widget = CardWidget.new().setup(view, "big")
	card_widget.name = "Card"
	card_widget.auto_hover = false
	card_widget.flip_on_hover = false
	card_widget.show_tooltip = false
	card_widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(card_widget)
	GameUi.resize_card(card_widget, CARD)
	# A card kind takes its own size as it enters the tree: sized again once it is in.
	card_widget.ready.connect(func(): GameUi.resize_card(card_widget, CARD))
	price_tag = OwnershipUi.PriceTag.new(card_id)
	price_tag.name = "Price"
	price_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(price_tag)
	# The modal joins the dialog only as it opens: its footer holds the two choices.
	for b in modal.footer.get_children():
		if b is GiltButton and (b as GiltButton).text == BUY:
			buy_button = b
		elif b is GiltButton and (b as GiltButton).text == CANCEL:
			cancel_button = b
	if buy_button != null:
		buy_button.set_meta(Sfx.BUTTON_META, "none")   # the purchase plays card_buy itself
		# Short of gems the Buy stays enabled (owner, 14 Dec 2026, #13): the purchase then offers the gem shop
		# (OwnershipUi.buy -> GemShortDialog) and the price above it already reads ember.
		var why := block_reason()
		var blocked := why != "" and not GemShortDialog.is_short(why)
		buy_button.disabled = blocked
		buy_button.tooltip_text = why if blocked else ""
	_focus_button = cancel_button
	modal.panel_size.y += CARD.y + PRICE_GAP + price_tag.custom_minimum_size.y + 16.0


## The card fades and rises into its place as the dialog opens (still under Reduce motion).
func _rise_in() -> void:
	if UIStyle.reduce_motion or card_widget == null:
		return
	card_widget.modulate.a = 0.0
	card_widget.fx_offset = Vector2(0, RISE)
	var tw := card_widget.create_tween().set_parallel(true)
	tw.tween_property(card_widget, "modulate:a", 1.0, UIStyle.dur(0.22)).set_delay(UIStyle.dur(0.05))
	tw.tween_property(card_widget, "fx_offset", Vector2.ZERO, UIStyle.dur(0.3)).set_delay(UIStyle.dur(0.05)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
