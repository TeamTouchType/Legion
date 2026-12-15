class_name GemShortDialog
extends ConfirmDialog
## Short of gems (owner, 14 Dec 2026, #13: "Any button that lets you do an action that costs gems if you click it but
## cant afford it it should bring up a modal that says would you like to purchase more gems?"). Every gem spend asks
## here when the purse is what stops it: the deny sound, then the game's ConfirmDialog "Not enough gems" with the
## owner's question, Cancel and the gold "Gem shop", which opens the gem shop the top bar's gem count opens
## (GemShopScreen.open_over) over the screen that asked; its Back returns there with the gems bought.
##
## Covered (design/owner-feedback-2026-12-14.md, Decisions log): a click on a locked card in the card list and the
## deck builder (its first copy), "Buy another copy"'s Buy in the deck builder, the deck builder's Buy missing, the
## Customise Card screen's BUY A COPY and SPIN, and the spin screen's SPIN AGAIN. Those buttons stay clickable while
## the gems are short (their prices read ember red); a block that is not about gems (a card that can't be bought)
## still disables them with its reason.
## Esc closes it before the screen under it sees the key (the screens read Esc in _input as their Back).
##
##   if GemShortDialog.offer_if_short(CardCollection.buy_block_reason(id), self):
##       return

const TITLE := "Not enough gems"
## The owner's words.
const TEXT := "Would you like to purchase more gems?"
const SHOP := "Gem shop"
const CANCEL := "Cancel"
## The dialog's eyebrow.
const TAG := "Gems"


## True when block reason `why` (CardCollection.buy_block_reason / spin_block_reason) is the purse being short.
static func is_short(why: String) -> bool:
	return why == CardCollection.NOT_ENOUGH_GEMS


## The deny sound and the dialog over `host` (the screen whose button was clicked; the gem shop opens over it).
## Returns the dialog (the one already open over `host` when there is one), or null without a host in the tree.
static func ask(host: Control) -> GemShortDialog:
	Sfx.play("deny")
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var shown := find(host)
	if shown != null:
		return shown
	var d := GemShortDialog.new()
	d._build(TAG, TITLE, TEXT, [ConfirmDialog.choice(SHOP, func(): open_shop(host), "primary"), ConfirmDialog.choice(CANCEL)])
	d.name = "GemShortDialog"
	host.add_child(d)
	d.modal.open(d)
	return d


## Opens the dialog over `host` when `why` says the gems are short (ask); false (nothing shown) otherwise.
static func offer_if_short(why: String, host: Control) -> bool:
	if not is_short(why):
		return false
	ask(host)
	return true


## The open dialog over `host` (null when none).
static func find(host: Node) -> GemShortDialog:
	if host == null or not is_instance_valid(host):
		return null
	for c in host.get_children():
		if c is GemShortDialog and not c.is_queued_for_deletion():
			return c
	return null


## Esc (or the pad's cancel) closes the dialog first: the screen under it reads Esc in its own _input as Back, which
## runs after this child's.
func _input(e: InputEvent) -> void:
	if is_queued_for_deletion():
		return
	var ke := e as InputEventKey
	if (ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE) \
			or (e is InputEventJoypadButton and e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()


## The gem shop over `host`, as the top bar's gem count opens it: over the count's screen (GiltTopBar.screen_of) when
## `host` holds that count, else over `host` itself (a full-window layer with no bar of its own, as the spin screen).
## Returns the shop.
static func open_shop(host: Control) -> GemShopScreen:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var over := host
	var count := OwnershipUi.gem_counter(host)
	if count != null and host.is_ancestor_of(count):
		var s := GiltTopBar.screen_of(count)
		if s != null and (s == host or s.is_ancestor_of(host)):
			over = s
	return GemShopScreen.open_over(over)
