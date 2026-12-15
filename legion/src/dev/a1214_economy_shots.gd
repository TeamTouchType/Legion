extends SceneTree
## Dev-only windowed evidence of group A's owner feedback of 14 Dec 2026 (design/owner-feedback-2026-12-14.md):
## #2 a copy's price capped at the spin price, #4 the card list's Quantity sort, #13 "Not enough gems" offering the gem
## shop, #15 the Decks page's incomplete deck (INCOMPLETE and the count only), #14 the tutorial's first-completion gems.
## Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/a1214_economy_shots.gd -- <absolute output dir> [only]
## `only`: decks | price | sort | short | tutorial (default: all). Uses its own collection, deck and profile files.

const PROFILE := "user://dev_a1214_profile.cfg"
const COLLECTION := "user://dev_a1214_collection.json"
const TAG_X := 12   # Tag Team - X (unit, 3 AP): 300 + 50 per copy owned, capped at the spin price

var out_dir := ""
var only := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://a1214"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	PlayerProfile.path_override = PROFILE
	_wipe()
	create_timer(240.0).timeout.connect(func(): quit())
	run.call_deferred()


func _wipe() -> void:
	for p in [PROFILE, COLLECTION, DeckStore.PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CardCollection.PATH = COLLECTION
	CardCollection.reset_cache()
	TutorialProgress.reset_cache()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _screen(c: Control) -> Control:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _wait(0.9)
	return c


func _cards(n: int, extra: bool = false, skip: int = 0) -> Array:
	var out := []
	var seen := 0
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) != extra:
			continue
		seen += 1
		if seen <= skip:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func _want(part: String) -> bool:
	return only == "" or only == part


func run() -> void:
	CardDB.ensure_loaded()
	if _want("decks"):
		await _decks()
	if _want("price"):
		await _price()
	if _want("sort"):
		await _sort()
	if _want("short"):
		await _short()
	if _want("tutorial"):
		await _tutorial()
	var fails := checks.filter(func(c): return not c[1]).size()
	print("SUMMARY %d checks, %d failed" % [checks.size(), fails])
	_wipe()
	quit()


# ------------------------------------------------------------------------------------------------------------ #15

func _decks() -> void:
	_wipe()
	GemBank.set_total(2480)
	var ids := _cards(5)
	CardCollection.grant(int(ids[0]))
	CardCollection.grant(int(ids[1]))
	DeckStore.save_deck("Ember Court", ids + [ids[0], ids[2]])
	DeckStore.set_description("Ember Court", "A long description that runs well past one line of the panel, so it wraps; " \
		+ "and then it carries on for a second line and a third line of text to fill the description to its limit.")
	var s: DeckListScreen = await _screen(DeckListScreen.new())
	s.panel.show_deck(s.shown_decks()[0], {"w": 3, "l": 2, "last": 1}, false)
	await _wait(0.5)
	var m := s.panel.missing
	_check("panel reads INCOMPLETE", m.visible and m.title_label.text == "INCOMPLETE", m.title_label.text)
	_check("panel reads the count", m.count_label.text == "5 missing", m.count_label.text)
	_check("no Buy missing", m.find_child("BuyMissing", true, false) == null)
	_check("charts shown", s.panel.stats().visible)
	var pr := s.panel.get_global_rect()
	_check("panel fits", pr.end.y <= CollectionUi.PANEL_BOTTOM + 0.5, pr)
	_check("delete inside", s.panel.delete_button.get_global_rect().end.y <= pr.end.y - 10.0,
		[s.panel.delete_button.get_global_rect(), pr])
	await _shot("deck_list_incomplete_panel_2026_12_14.png")


# ------------------------------------------------------------------------------------------------------------- #2

func _price() -> void:
	_wipe()
	GemBank.set_total(2480)
	for i in 12:
		CardCollection.grant(TAG_X)
	var spin := int(CardCollection.prices()["spin"])
	_check("12 copies: 300 + 600 capped at the spin price", CardCollection.buy_price(TAG_X) == spin,
		CardCollection.buy_price(TAG_X))
	var list: CardListScreen = await _screen(CardListScreen.new())
	list.customise_card(TAG_X)
	await _wait(1.0)
	var cs: CustomiseCardScreen = list.customise
	_check("BUY A COPY shows the cap", cs != null and cs.buy_button.price == spin, cs.buy_button.price if cs else -1)
	await _shot("price_cap_customise_2026_12_14.png")


# ------------------------------------------------------------------------------------------------------------- #4

func _sort() -> void:
	_wipe()
	GemBank.set_total(2480)
	var ids := _cards(30)
	var counts := {int(ids[9]): 5, int(ids[3]): 4, int(ids[17]): 3, int(ids[0]): 2, int(ids[25]): 2, int(ids[12]): 1}
	for id in counts:
		for k in int(counts[id]):
			CardCollection.grant(int(id))
	var list: CardListScreen = await _screen(CardListScreen.new())
	var b := list.browser
	var at := -1
	for i in b.sort_opt.item_count:
		if String(b.sort_opt.get_item_metadata(i)) == "qty":
			at = i
	_check("Quantity offered", at >= 0 and b.sort_opt.get_item_text(at) == "Quantity")
	b.sort_opt.select(at)
	b.sort_opt.item_selected.emit(at)
	await _wait(0.6)
	_check("most copies first", b.grid.get_child(0) == b.cell(int(ids[9])))
	await _shot("card_list_quantity_sort_2026_12_14.png")
	b.sort_opt.show_popup()
	await _wait(0.4)
	await _shot("card_list_quantity_sort_menu_2026_12_14.png")
	b.sort_opt.get_popup().hide()


# ------------------------------------------------------------------------------------------------------------ #13

func _short() -> void:
	_wipe()
	GemBank.set_total(60)
	var ids := _cards(40).filter(func(id): return String(CardDB.get_def(int(id)).get("category", "")) != "basic_unit")
	CardCollection.grant(int(ids[0]))
	var list: CardListScreen = await _screen(CardListScreen.new())
	var locked := -1
	for id in ids.slice(1):
		if CardCollection.buy_price(int(id)) > 60 and locked < 0:
			locked = int(id)
	var w := list.browser.cell_widget(locked)
	w.pressed.emit(w)
	await _wait(0.6)
	var d := GemShortDialog.find(list)
	_check("the question shows", d != null)
	_check("nothing bought", CardCollection.owned_count(locked) == 0 and GemBank.total() == 60)
	await _shot("gems_short_modal_2026_12_14.png")
	if d != null:
		d.press(GemShortDialog.SHOP)
		await _wait(0.8)
		var shop := root.find_children("GemShopScreen", "GemShopScreen", true, false)
		_check("Gem shop opens the gem shop", not shop.is_empty())
		await _shot("gems_short_shop_2026_12_14.png")
	# The Customise Card screen's SPIN / BUY A COPY short of gems: clickable, prices in ember.
	list = await _screen(CardListScreen.new())
	list.customise_card(int(ids[0]))
	await _wait(1.0)
	await _shot("gems_short_customise_2026_12_14.png")
	list.customise.spin()
	await _wait(0.6)
	_check("SPIN asks too", GemShortDialog.find(list.customise) != null)
	await _shot("gems_short_customise_modal_2026_12_14.png")


# ------------------------------------------------------------------------------------------------------------ #14

func _tutorial() -> void:
	_wipe()
	GemBank.set_total(320)
	var all := TutorialLessons.all()
	for i in all.size() - 1:
		TutorialProgress.mark_done(String(all[i]["id"]))
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	var h := TutorialHost.new()
	h.opp_delay = 0.0
	host.add_child(h)
	h.start({"lesson": all.size() - 1})
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	host.add_child(gs)
	await gs.attach(h.seats[TutorialLessons.PLAYER])
	gs.skip_effects()
	var o := TutorialOverlay.attach_to(gs, h)
	await _wait(2.4)
	h.step_index = h.step_count()
	o.refresh()
	await _wait(1.6)
	_check("banked as the card opens", GemBank.total() == 820 and o.reward_gems == 500, [GemBank.total(), o.reward_gems])
	await _shot("tutorial_complete_card_2026_12_14.png")
	o._on_exit()
	await _wait(1.4)
	var pg: PostGameScreen = o.reward_screen
	_check("the gem screen shows the 500", pg != null and pg.banked and pg.gems == 500)
	await _shot("tutorial_reward_gems_2026_12_14.png")
	if pg != null:
		pg.claim()
		await _wait(1.3)
		await _shot("tutorial_reward_gems_landing_2026_12_14.png")
		_check("count runs up from 320", pg.shown_total > 320 and pg.shown_total <= 820, pg.shown_total)
	await _wait(4.0)
	_check("total unchanged by the screen", GemBank.total() == 820, GemBank.total())
